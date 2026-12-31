#if os(iOS)
import AVFAudio
import Combine
import MediaPlayer

@MainActor
final class PadSystemNowPlaying {
    static let shared = PadSystemNowPlaying()

    private weak var owner: CompanionPlaybackController?
    private var commandsRegistered = false

    private init() {}

    static var audioPlaybackInterruptions: AnyPublisher<Void, Never> {
        let disconnects = NotificationCenter.default.publisher(for: AVAudioSession.routeChangeNotification)
            .filter { notification in
                notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue
            }
        return audioSessionDeactivations.merge(with: disconnects)
            .receive(on: DispatchQueue.main)
            .map { _ in () }
            .eraseToAnyPublisher()
    }

    private static var audioSessionDeactivations: AnyPublisher<Notification, Never> {
        let center = NotificationCenter.default
        #if compiler(>=6.4)
        if #available(iOS 27, *) {
            return center.publisher(for: AVAudioSession.didBecomeInactiveNotification)
                .filter { notification in
                    let context = notification.userInfo?[AVAudioSession.deactivationContextKey] as? AVAudioSession.DeactivationContext
                    return context?.source != .app
                }
                .eraseToAnyPublisher()
        }
        #endif
        return center.publisher(for: AVAudioSession.interruptionNotification)
            .filter { notification in
                notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt == AVAudioSession.InterruptionType.began.rawValue
            }
            .eraseToAnyPublisher()
    }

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
