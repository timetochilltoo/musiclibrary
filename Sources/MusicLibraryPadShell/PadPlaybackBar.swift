import SwiftUI

extension EnvironmentValues {
    @Entry var padShowsPlaybackBar = false
}

struct PadPlaybackBar: View {
    @ObservedObject var playback: CompanionPlaybackController
    let onPaused: (String, TimeInterval) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if playback.currentTrackID != nil {
                HStack(spacing: 12) {
                    Image(systemName: "music.note")
                        .foregroundStyle(.secondary)
                        .frame(width: 36, height: 36)
                        .background(.quaternary, in: .rect(cornerRadius: 8))
                        .accessibilityHidden(true)
                    Text(playback.currentTitle)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(2)
                    Spacer(minLength: 8)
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
}
