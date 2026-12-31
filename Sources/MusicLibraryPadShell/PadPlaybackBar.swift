import MusicReadOnlyClient
import SwiftUI

extension EnvironmentValues {
    @Entry var padShowsPlaybackBar = false
}

extension ReadOnlyTrack {
    func hasMappedAudio(using roots: [String: SMBRootAvailability]) -> Bool {
        assets.contains {
            if case .mapped = $0.resolve(using: roots) { return true }
            return false
        }
    }
}

extension ReadOnlyDisc {
    func firstMappedTrack(using roots: [String: SMBRootAvailability]) -> ReadOnlyTrack? {
        tracks.first { $0.hasMappedAudio(using: roots) }
    }
}

struct CompanionDiscNeighbors: Equatable {
    var discNumber: Int?
    var previous: ReadOnlyTrack?
    var next: ReadOnlyTrack?

    init(album: ReadOnlyAlbum?, trackID: String, roots: [String: SMBRootAvailability]) {
        guard let album, let disc = album.discs.first(where: { $0.tracks.contains { $0.id == trackID } }),
              let index = disc.tracks.firstIndex(where: { $0.id == trackID }) else { return }
        if album.discs.count > 1 { discNumber = disc.number }
        previous = disc.tracks[..<index].reversed().first { $0.hasMappedAudio(using: roots) }
        next = disc.tracks.dropFirst(index + 1).first { $0.hasMappedAudio(using: roots) }
    }
}

struct PadPlaybackBar: View {
    @ObservedObject var playback: CompanionPlaybackController
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title3) private var transportSymbolSize = 20.0
    let visibleAlbumID: String?
    let catalogueAlbum: (String) -> ReadOnlyAlbum?
    let playbackRoots: [String: SMBRootAvailability]
    let onOpenAlbum: (String) -> Void
    let onPlayTrack: (ReadOnlyTrack, ReadOnlyAlbum) -> Void
    let onSavePosition: (String, TimeInterval?) -> Void

    var body: some View {
        if playback.currentTrackID != nil || playback.openingTitle != nil {
            barContent
                .padding(.top, 8)
        }
    }

    private var barContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let trackID = playback.currentTrackID {
                let album = playback.currentAlbum.flatMap { catalogueAlbum($0.id) }
                let neighbors = CompanionDiscNeighbors(album: album, trackID: trackID, roots: playbackRoots)
                let stacked = horizontalSizeClass == .compact || dynamicTypeSize.isAccessibilitySize
                let layout = stacked
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                    : AnyLayout(HStackLayout(spacing: 12))
                layout {
                    trackContext(album: album, discNumber: neighbors.discNumber)
                    HStack(spacing: 0) {
                        trackStepButton("Previous Track", symbol: "backward.end.fill", track: neighbors.previous, album: album)
                        transportButton(playback.isPlaying ? "Pause" : "Resume",
                                        symbol: playback.isPlaying ? "pause.fill" : "play.fill") {
                            playback.togglePause { onSavePosition($0, $1) }
                        }
                        trackStepButton("Next Track", symbol: "forward.end.fill", track: neighbors.next, album: album)
                        transportButton("Stop Playback", symbol: "stop.fill") {
                            playback.stop(onSavePosition: onSavePosition)
                        }
                    }
                    .frame(maxWidth: stacked ? .infinity : nil)
                }
                PadPlaybackScrubber(playback: playback, onSavePosition: onSavePosition)
            }
            if let title = playback.openingTitle {
                if playback.currentTrackID != nil { Divider() }
                HStack(spacing: 12) {
                    ProgressView().controlSize(.small).accessibilityHidden(true)
                    Text(playback.isCancellingOpening ? "Finishing cancelled audio request…" : "Opening \(title)…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 2)
                    Spacer(minLength: 8)
                    if !playback.isCancellingOpening {
                        Button {
                            playback.cancelOpening()
                        } label: {
                            Label("Cancel Opening", systemImage: "xmark")
                                .labelStyle(.iconOnly)
                                .frame(width: 44, height: 44)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(minHeight: 44)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 5)
        .background(.regularMaterial)
        .overlay(alignment: .top) { Divider() }
    }

    private func trackStepButton(_ title: LocalizedStringKey, symbol: String, track: ReadOnlyTrack?, album: ReadOnlyAlbum?) -> some View {
        transportButton(title, symbol: symbol) {
            if let track, let album { onPlayTrack(track, album) }
        }
        .disabled(track == nil || playback.openingTitle != nil)
    }

    private func transportButton(_ title: LocalizedStringKey, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: min(transportSymbolSize, 30), weight: .semibold))
                .labelStyle(.iconOnly)
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder private func trackContext(album: ReadOnlyAlbum?, discNumber: Int?) -> some View {
        if let album, album.id != visibleAlbumID {
            Button {
                onOpenAlbum(album.id)
            } label: {
                HStack(spacing: 8) {
                    trackLabel(albumTitle: album.displayTitle, discNumber: discNumber, cover: album.coverThumbnail)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the playing album")
        } else {
            trackLabel(albumTitle: album?.displayTitle ?? playback.currentAlbum?.title,
                       discNumber: discNumber, cover: album?.coverThumbnail)
        }
    }

    private func trackLabel(albumTitle: String?, discNumber: Int?, cover: SnapshotCoverReference?) -> some View {
        HStack(spacing: 12) {
            if !dynamicTypeSize.isAccessibilitySize {
                PadAlbumCover(reference: cover, size: 36)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(playback.currentTitle)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2)
                if let albumTitle {
                    albumSubtitle(albumTitle, discNumber: discNumber)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                }
            }
            .accessibilityElement(children: .combine)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }

    private func albumSubtitle(_ title: String, discNumber: Int?) -> Text {
        if let discNumber { return Text("Disc \(discNumber) · \(title)") }
        return Text(title)
    }
}

private struct PadPlaybackScrubber: View {
    let playback: CompanionPlaybackController
    let onSavePosition: (String, TimeInterval?) -> Void
    @State private var time: CompanionPlaybackTime?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let time {
                PadPlaybackTimeline(time: time) { position in
                    playback.seek(to: position, sessionID: time.sessionID, onSeek: onSavePosition)
                }
                .id(time.sessionID)
            }
        }
        .onReceive(playback.playbackTime) { time = $0 }
    }
}

private struct PadPlaybackTimeline: View {
    let time: CompanionPlaybackTime
    let onSeek: (TimeInterval) -> Void
    @State private var isDragging = false
    @State private var dragPosition: TimeInterval?

    private var position: Binding<TimeInterval> {
        Binding(
            get: { dragPosition ?? time.elapsed },
            set: { position in
                if isDragging { dragPosition = position }
                else { onSeek(position) }
            }
        )
    }

    var body: some View {
        let pattern: Duration.TimeFormatStyle.Pattern = time.duration >= 3_600 ? .hourMinuteSecond : .minuteSecond
        let elapsed = Duration.seconds((dragPosition ?? time.elapsed).rounded(.down)).formatted(.time(pattern: pattern))
        let duration = Duration.seconds(time.duration.rounded(.down)).formatted(.time(pattern: pattern))
        VStack(spacing: 0) {
            if time.duration >= 1 {
                Slider(value: position, in: 0...time.duration, onEditingChanged: setDragging)
                .accessibilityLabel("Playback position")
                .accessibilityValue("\(elapsed) of \(duration)")
            }
            HStack {
                Text(elapsed)
                Spacer()
                Text(duration)
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Elapsed \(elapsed) of \(duration)")
            .accessibilityHidden(time.duration >= 1)
        }
    }

    private func setDragging(_ editing: Bool) {
        isDragging = editing
        if !editing, let dragPosition {
            self.dragPosition = nil
            onSeek(dragPosition)
        }
    }
}
