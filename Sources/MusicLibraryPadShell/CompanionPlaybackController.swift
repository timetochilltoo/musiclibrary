import AVFoundation
import Foundation
import MusicReadOnlyClient

@MainActor
public final class CompanionPlaybackController: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published public private(set) var currentTrackID: String?
    @Published public private(set) var currentTitle = "Nothing playing"
    @Published public private(set) var isPlaying = false
    @Published public private(set) var errorMessage: String?

    private var player: AVAudioPlayer?
    private var scopedRoot: URL?

    deinit { scopedRoot?.stopAccessingSecurityScopedResource() }

    public var currentPosition: TimeInterval? { player?.currentTime }

    @discardableResult
    public func play(_ track: ReadOnlyTrack, mappings: [SMBRootMapping], resumingAt position: TimeInterval? = nil) -> Bool {
        let roots = SMBRootMapping.checkAvailability(of: mappings)
        return play(track, roots: roots, resumingAt: position)
    }

    @discardableResult
    public func play(_ track: ReadOnlyTrack, roots: [String: SMBRootAvailability], resumingAt position: TimeInterval? = nil) -> Bool {
        var failure = "This track is not available through a mapped SMB root."
        for asset in track.assets {
            guard case .mapped(let url) = asset.resolve(using: roots),
                  case .available(let root) = roots[asset.storageRootID] else { continue }
            do {
                if try startPlayback(track, url: url, root: root, position: position) { return true }
                failure = "The mapped audio file could not start playing."
            } catch {
                failure = "Could not play this mapped audio file: \(error.localizedDescription)"
            }
        }
        errorMessage = failure
        return false
    }

    private func startPlayback(_ track: ReadOnlyTrack, url: URL, root: URL, position: TimeInterval?) throws -> Bool {
        let access = root.startAccessingSecurityScopedResource()
        var transferred = false
        defer { if access && !transferred { root.stopAccessingSecurityScopedResource() } }

        let folder = root.resolvingSymlinksInPath().path
        let prefix = folder.hasSuffix("/") ? folder : folder + "/"
        guard url.resolvingSymlinksInPath().path.hasPrefix(prefix),
              try url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true else {
            throw CocoaError(.fileReadUnknown, userInfo: [NSURLErrorKey: url])
        }
        let openedPlayer = try AVAudioPlayer(contentsOf: url)
        openedPlayer.delegate = self
        openedPlayer.prepareToPlay()
        if let position, position > 0, position < openedPlayer.duration - 3 { openedPlayer.currentTime = position }
        guard openedPlayer.play() else { return false }
        stop()
        player = openedPlayer
        scopedRoot = access ? root : nil
        transferred = true
        currentTrackID = track.id
        currentTitle = track.title
        isPlaying = true
        errorMessage = nil
        return true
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
        player?.stop()
        player = nil
        scopedRoot?.stopAccessingSecurityScopedResource()
        scopedRoot = nil
        currentTrackID = nil
        currentTitle = "Nothing playing"
        isPlaying = false
    }

    public func dismissError() { errorMessage = nil }

    nonisolated public func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finishedID = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let player = self.player, ObjectIdentifier(player) == finishedID else { return }
            self.stop()
        }
    }
}
