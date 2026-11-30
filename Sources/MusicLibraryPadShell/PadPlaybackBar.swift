import SwiftUI

extension EnvironmentValues {
    @Entry var padShowsPlaybackBar = false
}

struct PadPlaybackBar: View {
    @ObservedObject var playback: CompanionPlaybackController
    let visibleAlbumID: String?
    let catalogueTitle: (String) -> String?
    let onOpenAlbum: (String) -> Void
    let onPaused: (String, TimeInterval) -> Void

    var body: some View {
        if playback.currentTrackID != nil || playback.openingTitle != nil {
            barContent
                .padding(.top, 8)
        }
    }

    private var barContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            if playback.currentTrackID != nil {
                HStack(spacing: 12) {
                    trackContext
                    Button {
                        playback.togglePause(onPaused: onPaused)
                    } label: {
                        Label(playback.isPlaying ? "Pause" : "Resume",
                              systemImage: playback.isPlaying ? "pause.fill" : "play.fill")
                            .font(.title3.weight(.semibold))
                            .labelStyle(.iconOnly)
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
            }
            if let title = playback.openingTitle {
                if playback.currentTrackID != nil { Divider() }
                HStack(spacing: 12) {
                    ProgressView().controlSize(.small).accessibilityHidden(true)
                    Text(playback.isCancellingOpening ? "Finishing cancelled audio request…" : "Opening \(title)…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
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

    @ViewBuilder private var trackContext: some View {
        let album = playback.currentAlbum
        let albumTitle = album.flatMap { catalogueTitle($0.id) }
        if let album, let albumTitle, album.id != visibleAlbumID {
            Button {
                onOpenAlbum(album.id)
            } label: {
                HStack(spacing: 8) {
                    trackLabel(albumTitle: albumTitle)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the playing album")
        } else {
            trackLabel(albumTitle: albumTitle ?? album?.title)
        }
    }

    private func trackLabel(albumTitle: String?) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "music.note")
                .foregroundStyle(.secondary)
                .frame(width: 36, height: 36)
                .background(.quaternary, in: .rect(cornerRadius: 8))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(playback.currentTitle)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                if let albumTitle {
                    Text(albumTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .accessibilityElement(children: .combine)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
    }
}
