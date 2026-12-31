#if os(iOS)
import AVFAudio
import Combine
import MediaPlayer

@MainActor
final class PadSystemNowPlaying {
    static let shared = PadSystemNowPlaying()

    private weak var owner: CompanionPlaybackController?
    private var commandsRegistered = false
    private var seekSessionID: UUID?
    private var seekTarget: Any?
    private var transportSessionID: UUID?
    private var previousTarget: Any?
    private var nextTarget: Any?
    private var stopTarget: Any?
    private var toggleTarget: Any?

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
            configureSeek(for: nil)
            configureTransport(for: nil)
            return
        }

        owner = controller
        enableCommands()
        configureSeek(for: metadata.duration >= 1 ? metadata.sessionID : nil)
        configureTransport(for: metadata.sessionID)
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

    func updateTrackCommands(_ neighbors: CompanionDiscNeighbors?, for controller: CompanionPlaybackController) {
        guard owner === controller, let transportSessionID,
              transportSessionID == controller.activeSessionID else { return }
        let commands = MPRemoteCommandCenter.shared()
        commands.previousTrackCommand.isEnabled = neighbors?.previous != nil
        commands.nextTrackCommand.isEnabled = neighbors?.next != nil
    }

    private func configureTransport(for sessionID: UUID?) {
        guard transportSessionID != sessionID else { return }
        let commands = MPRemoteCommandCenter.shared()
        commands.previousTrackCommand.isEnabled = false
        commands.nextTrackCommand.isEnabled = false
        commands.stopCommand.isEnabled = false
        commands.togglePlayPauseCommand.isEnabled = false
        if let previousTarget { commands.previousTrackCommand.removeTarget(previousTarget) }
        if let nextTarget { commands.nextTrackCommand.removeTarget(nextTarget) }
        if let stopTarget { commands.stopCommand.removeTarget(stopTarget) }
        if let toggleTarget { commands.togglePlayPauseCommand.removeTarget(toggleTarget) }
        toggleTarget = nil
        stopTarget = nil
        previousTarget = nil
        nextTarget = nil
        transportSessionID = sessionID
        if let sessionID {
            previousTarget = registerTrackCommand(commands.previousTrackCommand, direction: .previous, sessionID: sessionID)
            nextTarget = registerTrackCommand(commands.nextTrackCommand, direction: .next, sessionID: sessionID)
            stopTarget = commands.stopCommand.addTarget { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.transportSessionID == sessionID else { return }
                    self.owner?.stopFromSystem(sessionID: sessionID)
                }
                return .success
            }
            toggleTarget = commands.togglePlayPauseCommand.addTarget { [weak self] _ in
                Task { @MainActor in
                    guard let self, self.transportSessionID == sessionID else { return }
                    self.owner?.togglePlayingFromSystem(sessionID: sessionID)
                }
                return .success
            }
            commands.stopCommand.isEnabled = true
            commands.togglePlayPauseCommand.isEnabled = true
        }
    }

    private func registerTrackCommand(_ command: MPRemoteCommand, direction: CompanionTrackDirection, sessionID: UUID) -> Any {
        command.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self, self.transportSessionID == sessionID else { return }
                self.owner?.stepFromSystem(direction, sessionID: sessionID)
            }
            return .success
        }
    }

    private func configureSeek(for sessionID: UUID?) {
        let command = MPRemoteCommandCenter.shared().changePlaybackPositionCommand
        if seekSessionID != sessionID {
            if let seekTarget { command.removeTarget(seekTarget) }
            seekTarget = nil
            seekSessionID = sessionID
            if let sessionID {
                seekTarget = command.addTarget { [weak self] event in
                    guard let event = event as? MPChangePlaybackPositionCommandEvent,
                          event.positionTime.isFinite else { return .commandFailed }
                    let position = event.positionTime
                    Task { @MainActor in
                        guard let self, self.seekSessionID == sessionID else { return }
                        self.owner?.seekFromSystem(to: position, sessionID: sessionID)
                    }
                    return .success
                }
            }
        }
        command.isEnabled = seekTarget != nil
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
