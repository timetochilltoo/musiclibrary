import AVFoundation
import Foundation
import MusicReadOnlyClient

@MainActor
public final class CompanionPlaybackController: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published public private(set) var currentTrackID: String?
    @Published public private(set) var currentTitle = "Nothing playing"
    @Published public private(set) var isPlaying = false
    @Published public private(set) var errorMessage: String?
    @Published public private(set) var openingTitle: String?
    @Published public private(set) var isCancellingOpening = false

    private let prepare: CompanionAudioPreparation
    private let start: (AVAudioPlayer) -> Bool
    private var activeAudio: PreparedCompanionAudio?
    private var player: AVAudioPlayer? { activeAudio?.player }

    public override convenience init() {
        self.init(prepare: PreparedCompanionAudio.load, start: { $0.play() })
    }

    init(prepare: @escaping CompanionAudioPreparation, start: @escaping (AVAudioPlayer) -> Bool) {
        self.prepare = prepare
        self.start = start
        super.init()
    }

    public var currentPosition: TimeInterval? { player?.currentTime }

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

    private func play(
        _ track: ReadOnlyTrack, resumingAt position: TimeInterval?, onReplaced: (String, TimeInterval?) -> Void,
        resolveRoots: () async -> [String: SMBRootAvailability]
    ) async -> Bool {
        guard openingTitle == nil, !Task.isCancelled else { return false }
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
                isPlaying = true
                errorMessage = nil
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
        guard let player else { return }
        if player.isPlaying {
            player.pause()
            isPlaying = false
        } else {
            isPlaying = player.play()
            if !isPlaying { errorMessage = "The mapped audio file could not resume playing." }
        }
    }

    public func stop() {
        cancelOpening()
        stopActiveAudio()
    }

    private func stopActiveAudio() {
        player?.stop()
        activeAudio = nil
        currentTrackID = nil
        currentTitle = "Nothing playing"
        isPlaying = false
    }

    public func dismissError() { errorMessage = nil }

    nonisolated public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finishedID = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let player = self.player, ObjectIdentifier(player) == finishedID else { return }
            self.stopActiveAudio()
        }
    }
}

typealias CompanionAudioPreparation = @Sendable (URL, URL, TimeInterval?) async throws -> PreparedCompanionAudio

// The worker prepares the player, then hands it to the main actor. It never
// accesses the player after transfer. This value also owns the folder grant.
final class PreparedCompanionAudio: @unchecked Sendable {
    private static let queue = DispatchQueue(label: "MusicLibrary.companion-audio-open", qos: .userInitiated)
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
        if let position, position > 0, position < player.duration - 3 { player.currentTime = position }
        guard player.prepareToPlay() else {
            throw CocoaError(.fileReadUnknown, userInfo: [NSURLErrorKey: url])
        }
        transferred = true
        return PreparedCompanionAudio(player: player, scopedRoot: access ? root : nil)
    }
}
