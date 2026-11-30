import MusicReadOnlyClient
import SwiftUI

enum PadAlbumLayout: String, CaseIterable {
    case automatic
    case grid
    case list

    var label: LocalizedStringKey {
        switch self {
        case .automatic: "Automatic"
        case .grid: "Grid"
        case .list: "List"
        }
    }

    func usesGrid(in sizeClass: UserInterfaceSizeClass?, dynamicType: DynamicTypeSize) -> Bool {
        switch self {
        case .automatic: sizeClass == .regular && !dynamicType.isAccessibilitySize
        case .grid: true
        case .list: false
        }
    }
}

struct PadAlbumGrid<AlbumLink: View>: View {
    let albums: [ReadOnlyAlbum]
    let heading: LocalizedStringKey?
    @ViewBuilder let link: (ReadOnlyAlbum) -> AlbumLink

    @ScaledMetric(relativeTo: .body) private var minimumWidth: CGFloat = 142

    var body: some View {
        let width = min(minimumWidth, 200)
        if let heading {
            Text(heading).font(.headline).accessibilityAddTraits(.isHeader)
        }
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: width, maximum: max(186, width)), spacing: 16, alignment: .top)],
            alignment: .leading, spacing: 22
        ) {
            ForEach(albums, content: link)
        }
    }
}

struct PadAlbumTile: View {
    let album: ReadOnlyAlbum
    let isFavourite: Bool
    let playCount: Int

    var body: some View {
        let details = metadata
        VStack(alignment: .leading, spacing: 5) {
            PadAlbumCover(reference: album.coverThumbnail)
                .overlay(alignment: .topTrailing) {
                    if isFavourite {
                        Image(systemName: "star.fill")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.yellow)
                            .padding(7)
                            .background(.black.opacity(0.72), in: .circle)
                            .padding(7)
                            .accessibilityLabel("Favourite")
                    }
                }
            Text(album.displayTitle)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
            if let artist = album.albumArtist, !artist.isEmpty {
                Text(artist)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if !details.isEmpty {
                Text(details)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
    }

    private var metadata: String {
        var parts: [String] = []
        if let year = album.releaseYear { parts.append(String(year)) }
        if album.hasCD { parts.append("CD") }
        if album.hasDigital { parts.append("Digital") }
        if let rating = album.rating { parts.append("\(rating)★") }
        if playCount > 0 { parts.append("\(playCount) play\(playCount == 1 ? "" : "s")") }
        return parts.joined(separator: " · ")
    }
}
