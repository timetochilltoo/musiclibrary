#if os(iOS)
import AVFAudio
import Combine
import MediaPlayer
import MusicReadOnlyClient
import UIKit

struct PadSystemArtworkRequest: Equatable {
    let sessionID: UUID
    let reference: SnapshotCoverReference?
    let generation: Int
}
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
    private var artworkRequest: PadSystemArtworkRequest?
    private var artworkLoad: Task<Void, Never>?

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
            cancelArtworkLoad()
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            let commands = MPRemoteCommandCenter.shared()
            commands.playCommand.isEnabled = false
            commands.pauseCommand.isEnabled = false
            configureSeek(for: nil)
            configureTransport(for: nil)
            return
        }

        let center = MPNowPlayingInfoCenter.default()
        let sameSession = owner === controller && transportSessionID == metadata.sessionID
        if !sameSession { cancelArtworkLoad() }
        let artwork = sameSession ? center.nowPlayingInfo?[MPMediaItemPropertyArtwork] : nil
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
        if let artist = metadata.albumArtist {
            info[MPMediaItemPropertyAlbumArtist] = artist
            info[MPMediaItemPropertyArtist] = artist
        }
        info[MPMediaItemPropertyArtwork] = artwork
        center.nowPlayingInfo = info
    }

    func loadArtwork(_ request: PadSystemArtworkRequest, using loader: PadCoverLoader,
                     for controller: CompanionPlaybackController) {
        guard owner === controller, transportSessionID == request.sessionID,
              artworkRequest != request else { return }
        cancelArtworkLoad()
        artworkRequest = request
        updateArtwork(nil, sessionID: request.sessionID, for: controller)
        guard let reference = request.reference else { return }
        artworkLoad = Task { [weak self, weak controller] in
            guard let image = await loader.image(for: reference), !Task.isCancelled,
                  let self, let controller, self.artworkRequest == request else { return }
            self.updateArtwork(image, sessionID: request.sessionID, for: controller)
        }
    }

    private func cancelArtworkLoad() {
        artworkLoad?.cancel()
        artworkLoad = nil
        artworkRequest = nil
    }

    private func updateArtwork(_ image: CGImage?, sessionID: UUID, for controller: CompanionPlaybackController) {
        let center = MPNowPlayingInfoCenter.default()
        guard owner === controller, transportSessionID == sessionID,
              controller.activeSessionID == sessionID, var info = center.nowPlayingInfo else { return }
        info[MPMediaItemPropertyArtwork] = image.map(Self.makeArtwork)
        center.nowPlayingInfo = info
    }

    private nonisolated static func makeArtwork(from image: CGImage) -> MPMediaItemArtwork {
        let cover = UIImage(cgImage: image)
        return MPMediaItemArtwork(boundsSize: cover.size) { size in
            guard size.width >= 1, size.height >= 1,
                  size.width <= cover.size.width, size.height <= cover.size.height,
                  size != cover.size else { return cover }
            let scale = min(size.width / cover.size.width, size.height / cover.size.height)
            let width = cover.size.width * scale
            let height = cover.size.height * scale
            let rect = CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2,
                              width: width, height: height)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            return UIGraphicsImageRenderer(size: size, format: format).image { _ in
                cover.draw(in: rect)
            }
        }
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
