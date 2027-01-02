import AVFoundation
import Combine
import Foundation
import MusicReadOnlyClient

public enum CompanionPlaybackEnd: Equatable, Sendable {
    case completed(trackID: String)
    case interrupted(trackID: String, position: TimeInterval?)
}

struct CompanionPlaybackAlbum: Equatable {
    let id: String
    let title: String
    let artist: String?

    init(id: String, title: String, artist: String? = nil) {
        self.id = id
        self.title = title
        let credit = artist?.trimmingCharacters(in: .whitespacesAndNewlines)
        self.artist = credit.flatMap { $0.isEmpty ? nil : $0 }
    }

    init(_ album: ReadOnlyAlbum) {
        self.init(id: album.id, title: album.displayTitle, artist: album.albumArtist)
    }
}

struct CompanionPlaybackEnding: Sendable {
    let outcome: CompanionPlaybackEnd
    let albumID: String?
    let continuationID: UUID?
}

struct CompanionPlaybackTime: Equatable {
    let sessionID: UUID
    let elapsed: TimeInterval
    let duration: TimeInterval
}

struct CompanionNowPlaying: Equatable {
    let sessionID: UUID
    let title: String
    let albumTitle: String?
    let albumArtist: String?
    let elapsed: TimeInterval
    let duration: TimeInterval
    let isPlaying: Bool
}

enum CompanionTrackDirection: Equatable, Sendable {
    case previous
    case next
}

@MainActor
public final class CompanionPlaybackController: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published public private(set) var currentTrackID: String?
    @Published public private(set) var currentTitle = "Nothing playing"
    @Published private(set) var currentAlbum: CompanionPlaybackAlbum?
    @Published public private(set) var isPlaying = false
    @Published public private(set) var errorMessage: String?
    @Published public private(set) var openingTitle: String?
    @Published public private(set) var isCancellingOpening = false

    private let prepare: CompanionAudioPreparation
    private let start: (AVAudioPlayer) -> Bool
    private let ended = PassthroughSubject<CompanionPlaybackEnding, Never>()
    private let time = CurrentValueSubject<CompanionPlaybackTime?, Never>(nil)
    private let systemMetadata = CurrentValueSubject<CompanionNowPlaying?, Never>(nil)
    private let systemPositionChanged = PassthroughSubject<(trackID: String, position: TimeInterval?), Never>()
    private let systemTrackStep = PassthroughSubject<(direction: CompanionTrackDirection, sessionID: UUID), Never>()
    private var activeAudio: PreparedCompanionAudio?
    private var pendingContinuationID: UUID?
    private var lastUsablePosition: TimeInterval?
    private var positionSampler: Task<Void, Never>?
    private var player: AVAudioPlayer? { activeAudio?.player }

    public override convenience init() {
        self.init(prepare: PreparedCompanionAudio.load, start: { $0.play() })
    }

    init(prepare: @escaping CompanionAudioPreparation, start: @escaping (AVAudioPlayer) -> Bool) {
        self.prepare = prepare
        self.start = start
        super.init()
    }

    deinit { positionSampler?.cancel() }

    public var playbackEnded: AnyPublisher<CompanionPlaybackEnd, Never> {
        ended.map(\.outcome).eraseToAnyPublisher()
    }
    var playbackEnding: AnyPublisher<CompanionPlaybackEnding, Never> { ended.eraseToAnyPublisher() }
    var playbackTime: AnyPublisher<CompanionPlaybackTime?, Never> { time.eraseToAnyPublisher() }
    var activeSessionID: UUID? { activeAudio?.id }
    var nowPlaying: AnyPublisher<CompanionNowPlaying?, Never> { systemMetadata.eraseToAnyPublisher() }
    var systemResumePositions: AnyPublisher<(trackID: String, position: TimeInterval?), Never> {
        systemPositionChanged.eraseToAnyPublisher()
    }
    var systemTrackSteps: AnyPublisher<(direction: CompanionTrackDirection, sessionID: UUID), Never> {
        systemTrackStep.eraseToAnyPublisher()
    }

    func stepFromSystem(_ direction: CompanionTrackDirection, sessionID: UUID) {
        guard activeSessionID == sessionID, openingTitle == nil else { return }
        systemTrackStep.send((direction, sessionID))
    }

    public var currentPosition: TimeInterval? {
        guard let player else { return nil }
        let position = player.currentTime
        guard position.isFinite, position > 0, position < player.duration else { return lastUsablePosition }
        return max(position, lastUsablePosition ?? 0)
    }

    @discardableResult
    public func play(_ track: ReadOnlyTrack, mappings: [SMBRootMapping], resumingAt position: TimeInterval? = nil) async -> Bool {
        await play(track, resumingAt: position, onReplaced: { _, _ in }) {
            await Task.detached(priority: .userInitiated) { SMBRootMapping.checkAvailability(of: mappings) }.value
        }
    }

    @discardableResult
    public func play(
        _ track: ReadOnlyTrack, roots: [String: SMBRootAvailability], resumingAt position: TimeInterval? = nil,
        onReplaced: (String, TimeInterval?) -> Void = { _, _ in }
    ) async -> Bool {
        await play(track, resumingAt: position, onReplaced: onReplaced) { roots }
    }

    @discardableResult
    func play(
        _ track: ReadOnlyTrack, album: CompanionPlaybackAlbum, roots: [String: SMBRootAvailability],
        resumingAt position: TimeInterval? = nil, afterCompletion continuationID: UUID? = nil,
        replacingSessionID: UUID? = nil,
        onReplaced: (String, TimeInterval?) -> Void = { _, _ in }
    ) async -> Bool {
        await play(track, album: album, resumingAt: position, afterCompletion: continuationID,
                   replacingSessionID: replacingSessionID, onReplaced: onReplaced) { roots }
    }

    private func play(
        _ track: ReadOnlyTrack, album: CompanionPlaybackAlbum? = nil, resumingAt position: TimeInterval?,
        afterCompletion continuationID: UUID? = nil, replacingSessionID: UUID? = nil,
        onReplaced: (String, TimeInterval?) -> Void,
        resolveRoots: () async -> [String: SMBRootAvailability]
    ) async -> Bool {
        guard openingTitle == nil, !Task.isCancelled else { return false }
        if let continuationID, continuationID != pendingContinuationID { return false }
        if let replacingSessionID, replacingSessionID != activeSessionID { return false }
        pendingContinuationID = nil
        openingTitle = track.title
        errorMessage = nil
        defer {
            openingTitle = nil
            isCancellingOpening = false
        }

        let roots = await resolveRoots()
        var failure = "This track is not available through a mapped SMB root."
        for asset in track.assets {
            guard !isCancellingOpening, !Task.isCancelled else { return false }
            guard case .mapped(let url) = asset.resolve(using: roots),
                  case .available(let root) = roots[asset.storageRootID] else { continue }
            do {
                let prepared = try await prepare(url, root, position)
                guard !isCancellingOpening, !Task.isCancelled else { return false }
                prepared.player.delegate = self
                guard start(prepared.player) else {
                    failure = "The mapped audio file could not start playing."
                    continue
                }
                let previousTrack = currentTrackID
                let previousPosition = currentPosition
                stopActiveAudio()
                activeAudio = prepared
                currentTrackID = track.id
                currentTitle = track.title
                currentAlbum = album
                isPlaying = true
                errorMessage = nil
                samplePosition()
                publishNowPlaying()
                startPositionSampling()
                if let previousTrack { onReplaced(previousTrack, previousPosition) }
                return true
            } catch {
                failure = "Could not play this mapped audio file: \(error.localizedDescription)"
            }
        }
        guard !isCancellingOpening, !Task.isCancelled else { return false }
        errorMessage = failure
        return false
    }

    public func cancelOpening() {
        if openingTitle != nil { isCancellingOpening = true }
    }

    public func togglePause() {
        togglePause(onPaused: { _, _ in })
    }

    func togglePause(onPaused: (String, TimeInterval) -> Void) {
        guard let player else { return }
        if isPlaying {
            samplePosition()
            player.pause()
            isPlaying = false
            publishNowPlaying()
            if let currentTrackID, let currentPosition { onPaused(currentTrackID, currentPosition) }
        } else {
            if let position = currentPosition, player.currentTime != position {
                player.currentTime = position
            }
            guard start(player) else {
                finishPlayback(playerID: ObjectIdentifier(player), completed: false)
                return
            }
            isPlaying = true
            samplePosition()
            publishNowPlaying()
        }
    }

    func setPlayingFromSystem(_ shouldPlay: Bool) {
        guard currentTrackID != nil, shouldPlay != isPlaying else { return }
        togglePause { systemPositionChanged.send(($0, $1)) }
    }

    func togglePlayingFromSystem(sessionID: UUID) {
        guard activeSessionID == sessionID else { return }
        setPlayingFromSystem(!isPlaying)
    }

    func audioSessionWasInterrupted() {
        pendingContinuationID = nil
        cancelOpening()
        setPlayingFromSystem(false)
    }

    func seek(to requested: TimeInterval, sessionID: UUID, onSeek: (String, TimeInterval?) -> Void) {
        guard let activeAudio, activeAudio.id == sessionID, let currentTrackID,
              requested.isFinite else { return }
        let player = activeAudio.player
        let duration = player.duration
        guard duration.isFinite, duration >= 1 else { return }
        // Keep the decoder before EOF, including when the slider is dragged all the way right.
        let position = min(max(requested, 0), duration - 0.1)
        player.currentTime = position
        lastUsablePosition = position > 0 ? position : nil
        publishTime()
        publishNowPlaying()
        onSeek(currentTrackID, lastUsablePosition)
    }

    func seekFromSystem(to position: TimeInterval, sessionID: UUID) {
        seek(to: position, sessionID: sessionID) { systemPositionChanged.send(($0, $1)) }
    }

    public func stop() {
        cancelOpening()
        stopActiveAudio()
    }

    func stop(onSavePosition: (String, TimeInterval?) -> Void) {
        if let currentTrackID { onSavePosition(currentTrackID, currentPosition) }
        stop()
    }

    func stopFromSystem(sessionID: UUID) {
        guard activeSessionID == sessionID else { return }
        stop { systemPositionChanged.send(($0, $1)) }
    }

    private func stopActiveAudio() {
        pendingContinuationID = nil
        positionSampler?.cancel()
        positionSampler = nil
        lastUsablePosition = nil
        player?.stop()
        activeAudio = nil
        currentTrackID = nil
        currentTitle = "Nothing playing"
        currentAlbum = nil
        isPlaying = false
        if time.value != nil { time.send(nil) }
        if systemMetadata.value != nil { systemMetadata.send(nil) }
    }

    public func dismissError() { errorMessage = nil }

    private func startPositionSampling() {
        positionSampler = Task { [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(1)) }
                catch { return }
                guard let self, !Task.isCancelled else { return }
                self.samplePosition()
            }
        }
    }

    func samplePosition() {
        guard isPlaying else { return }
        lastUsablePosition = currentPosition
        publishTime()
    }

    private func publishTime() {
        guard let activeAudio else { return }
        let duration = activeAudio.player.duration
        guard duration.isFinite, duration > 0 else { return }
        let sample = CompanionPlaybackTime(sessionID: activeAudio.id, elapsed: min(lastUsablePosition ?? 0, duration), duration: duration)
        if time.value != sample { time.send(sample) }
    }

    private func publishNowPlaying() {
        guard let activeAudio, activeAudio.player.duration.isFinite, activeAudio.player.duration > 0 else { return }
        systemMetadata.send(.init(sessionID: activeAudio.id, title: currentTitle, albumTitle: currentAlbum?.title,
                                  albumArtist: currentAlbum?.artist,
                                  elapsed: currentPosition ?? 0, duration: activeAudio.player.duration, isPlaying: isPlaying))
    }

    nonisolated public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        enqueuePlaybackEnd(for: player, completed: flag)
    }

    nonisolated public func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: (any Error)?) {
        enqueuePlaybackEnd(for: player, completed: false)
    }

    nonisolated private func enqueuePlaybackEnd(for player: AVAudioPlayer, completed: Bool) {
        let playerID = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            self?.finishPlayback(playerID: playerID, completed: completed)
        }
    }

    func finishPlayback(playerID: ObjectIdentifier, completed: Bool) {
        guard let activeAudio, ObjectIdentifier(activeAudio.player) == playerID, let trackID = currentTrackID else { return }
        let albumID = currentAlbum?.id
        let canAdvance = isPlaying && openingTitle == nil && albumID != nil
        let position = completed ? nil : currentPosition
        stopActiveAudio()
        if completed {
            if canAdvance { pendingContinuationID = activeAudio.id }
            ended.send(.init(outcome: .completed(trackID: trackID), albumID: albumID, continuationID: pendingContinuationID))
        } else {
            errorMessage = "Playback stopped before the track ended. Check the playback folder and try again."
            ended.send(.init(outcome: .interrupted(trackID: trackID, position: position), albumID: albumID, continuationID: nil))
        }
    }
}

typealias CompanionAudioPreparation = @Sendable (URL, URL, TimeInterval?) async throws -> PreparedCompanionAudio

// The worker prepares the player, then hands it to the main actor. It never
// accesses the player after transfer. This value also owns the folder grant.
final class PreparedCompanionAudio: @unchecked Sendable {
    private static let queue = DispatchQueue(label: "MusicLibrary.companion-audio-open", qos: .userInitiated)
    let id = UUID()
    let player: AVAudioPlayer
    private let scopedRoot: URL?

    init(player: AVAudioPlayer, scopedRoot: URL? = nil) {
        self.player = player
        self.scopedRoot = scopedRoot
    }

    deinit { scopedRoot?.stopAccessingSecurityScopedResource() }

    static func load(url: URL, root: URL, position: TimeInterval?) async throws -> PreparedCompanionAudio {
        try await withCheckedThrowingContinuation { continuation in
            queue.async {
                continuation.resume(with: Result { try open(url: url, root: root, position: position) })
            }
        }
    }

    private static func open(url: URL, root: URL, position: TimeInterval?) throws -> PreparedCompanionAudio {
        let access = root.startAccessingSecurityScopedResource()
        var transferred = false
        defer { if access && !transferred { root.stopAccessingSecurityScopedResource() } }

        let folder = root.resolvingSymlinksInPath().path
        let prefix = folder.hasSuffix("/") ? folder : folder + "/"
        guard url.resolvingSymlinksInPath().path.hasPrefix(prefix),
              try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw CocoaError(.fileReadUnknown, userInfo: [NSURLErrorKey: url])
        }
        let player = try AVAudioPlayer(contentsOf: url)
        if let position, position.isFinite, position > 0, position < player.duration { player.currentTime = position }
        guard player.prepareToPlay() else {
            throw CocoaError(.fileReadUnknown, userInfo: [NSURLErrorKey: url])
        }
        transferred = true
        return PreparedCompanionAudio(player: player, scopedRoot: access ? root : nil)
    }
}
