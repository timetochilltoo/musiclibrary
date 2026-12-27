#if os(iOS)
import MediaPlayer

@MainActor
final class PadSystemNowPlaying {
    static let shared = PadSystemNowPlaying()

    private weak var owner: CompanionPlaybackController?
    private var commandsRegistered = false

    private init() {}

    func update(_ metadata: CompanionNowPlaying?, for controller: CompanionPlaybackController) {
        guard let metadata else {
            guard owner === controller else { return }
            owner = nil
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            let commands = MPRemoteCommandCenter.shared()
            commands.playCommand.isEnabled = false
            commands.pauseCommand.isEnabled = false
            return
        }

        owner = controller
        enableCommands()
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: metadata.title,
            MPMediaItemPropertyPlaybackDuration: metadata.duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: metadata.elapsed,
            MPNowPlayingInfoPropertyPlaybackRate: metadata.isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue
        ]
        if let albumTitle = metadata.albumTitle { info[MPMediaItemPropertyAlbumTitle] = albumTitle }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func enableCommands() {
        let commands = MPRemoteCommandCenter.shared()
        if !commandsRegistered {
            commands.playCommand.addTarget { [weak self] _ in
                Task { @MainActor in self?.owner?.setPlayingFromSystem(true) }
                return .success
            }
            commands.pauseCommand.addTarget { [weak self] _ in
                Task { @MainActor in self?.owner?.setPlayingFromSystem(false) }
                return .success
            }
            commandsRegistered = true
        }
        commands.playCommand.isEnabled = true
        commands.pauseCommand.isEnabled = true
    }
}
#endif
