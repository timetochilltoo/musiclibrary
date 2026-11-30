import MusicReadOnlyClient
import SwiftUI

actor PadCoverLoader {
    private let client: SnapshotClient
    private let images = NSCache<NSString, CGImage>()

    init(cacheDirectory: URL) {
        client = SnapshotClient(cacheDirectory: cacheDirectory)
        images.countLimit = 128
        images.totalCostLimit = 12 * 1024 * 1024
    }

    func image(for reference: SnapshotCoverReference) -> CGImage? {
        guard !Task.isCancelled else { return nil }
        let key = "\(reference.sha256)-\(reference.byteCount)" as NSString
        if let image = images.object(forKey: key) { return image }
        guard let image = client.localCoverImage(for: reference) else { return nil }
        images.setObject(image, forKey: key, cost: image.bytesPerRow * image.height)
        return image
    }
}

struct PadCoverContext: Sendable {
    let loader: PadCoverLoader
    let generation: Int
}

private struct PadCoverContextKey: EnvironmentKey {
    static let defaultValue: PadCoverContext? = nil
}

extension EnvironmentValues {
    var padCoverContext: PadCoverContext? {
        get { self[PadCoverContextKey.self] }
        set { self[PadCoverContextKey.self] = newValue }
    }
}

struct PadAlbumCover: View {
    private struct Request: Equatable {
        let reference: SnapshotCoverReference
        let loader: ObjectIdentifier
        let generation: Int
    }

    let reference: SnapshotCoverReference?
    var size: CGFloat? = nil
    @Environment(\.padCoverContext) private var context
    @State private var loadedRequest: Request?
    @State private var image: CGImage?

    private var request: Request? {
        guard let context, let reference else { return nil }
        return Request(reference: reference, loader: ObjectIdentifier(context.loader), generation: context.generation)
    }

    var body: some View {
        let request = request
        ZStack {
            Rectangle().fill(.quaternary)
            if let image, let request, loadedRequest == request {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .scaledToFit()
            } else {
                Image(systemName: "music.note")
                    .font(.system(size: (size ?? 132) * 0.34, weight: .medium))
                    .foregroundStyle(.secondary)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: size.map { $0 * 0.14 } ?? 12))
        .accessibilityHidden(true)
        .task(id: request) {
            guard let request, let context else {
                image = nil
                loadedRequest = nil
                return
            }
            let result = await context.loader.image(for: request.reference)
            guard !Task.isCancelled else { return }
            image = result
            loadedRequest = request
        }
    }
}
