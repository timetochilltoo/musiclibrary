import Foundation
import ImageIO
import MusicDomain
import MusicPersistence
import MusicReadOnlyClient
import Testing
import UniformTypeIdentifiers
@testable import MusicApplication

@MainActor
@Test("Mac snapshot publishes bounded thumbnails for selected managed covers and commits them before the manifest")
func publishesManagedSnapshotArtwork() async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: "SnapshotArtwork-\(UUID())")
    let files = FileManager.default
    defer { try? files.removeItem(at: root) }
    let store = try await LibraryStore(recoveryFixtureDirectory: root)
    let database = try MusicDatabase(url: root.appending(path: "MusicLibrary.sqlite"))
    let music = try await database.createStorageRoot(.init(
        displayName: "Shared", lastKnownPath: root.appending(path: "SyntheticMusic").path, bookmarkData: nil, scope: .nasPublished
    ))
    let artwork = root.appending(path: "Artwork")
    let destination = root.appending(path: "Shared")
    let coverFolder = destination.appending(path: SnapshotArtwork.directoryName)
    try files.createDirectory(at: artwork, withIntermediateDirectories: true)
    let front = artwork.appending(path: "Selected.jpg")
    let second = artwork.appending(path: "Duplicate.jpg")
    let outside = root.appending(path: "Legacy.jpg")
    let linked = artwork.appending(path: "Linked.jpg")
    let oversized = artwork.appending(path: "Oversized.jpg")
    let missing = artwork.appending(path: "Missing.jpg")
    let red = try fixtureArtwork(red: true)
    for url in [front, second, outside] { try red.write(to: url) }
    try files.createSymbolicLink(at: linked, withDestinationURL: outside)
    try Data().write(to: oversized)
    let handle = try FileHandle(forWritingTo: oversized)
    try handle.truncate(atOffset: 32 * 1024 * 1024 + 1)
    try handle.close()

    for url in [front, second, outside, linked, oversized, missing] {
        let title = url.deletingPathExtension().lastPathComponent
        let id = try await seedArtworkAlbum(title, rootID: music.id, database: database)
        _ = try await database.addAlbumArtwork(albumID: id, localPath: url.path)
    }
    let backOnly = try await seedArtworkAlbum("Back only", rootID: music.id, database: database)
    _ = try await database.addAlbumArtwork(albumID: backOnly, localPath: front.path, role: .back)
    let privateAlbum = try await database.createAlbum(.init(title: "Mac only"))
    _ = try await database.addAlbumArtwork(albumID: privateAlbum.id, localPath: front.path)

    let first = try await store.publishSnapshot(to: destination)
    let json = try Data(contentsOf: destination.appending(path: first.fileName))
    let payload = try JSONDecoder().decode(ArtworkFixturePayload.self, from: json)
    let reference = try #require(payload.albums.first(where: { $0.title == "Selected" })?.coverThumbnail)
    #expect(payload.albums.filter { $0.coverThumbnail != nil }.map(\.title).sorted() == ["Duplicate", "Selected"])
    #expect(payload.albums.count == 7)
    #expect(payload.albums.first(where: { $0.title == "Duplicate" })?.coverThumbnail == reference)
    #expect(!String(decoding: json, as: UTF8.self).contains(root.path))
    #expect(SnapshotPublisher.digest(json) == first.sha256)
    let blob = coverFolder.appending(path: reference.sha256 + ".jpg")
    let bytes = try Data(contentsOf: blob)
    let companion = SnapshotClient(cacheDirectory: root.appending(path: "CompanionCache"))
    #expect(try companion.update(from: destination))
    let companionCover = try #require(companion.localCatalogue()?.albums.first(where: { $0.title == "Selected" })?.coverThumbnail)
    #expect(companionCover.sha256 == reference.sha256 && companionCover.byteCount == reference.byteCount)
    #expect(companion.localCoverData(for: companionCover) == bytes)
    #expect(bytes.count == reference.byteCount && bytes.count <= SnapshotArtwork.maxThumbnailBytes)
    #expect(SnapshotPublisher.digest(bytes) == reference.sha256)
    let decoded = try #require(CGImageSourceCreateWithData(bytes as CFData, nil))
    #expect(CGImageSourceGetType(decoded) == UTType.jpeg.identifier as CFString)
    let image = try #require(CGImageSourceCreateImageAtIndex(decoded, 0, nil))
    #expect(image.width == 160 && image.height == 320)
    let properties = CGImageSourceCopyPropertiesAtIndex(decoded, 0, nil) as? [CFString: Any]
    #expect(properties?[kCGImagePropertyGPSDictionary] == nil)
    #expect(try files.contentsOfDirectory(atPath: coverFolder.path) == [blob.lastPathComponent])

    try Data([1, 2]).write(to: blob)
    let repeated = try await store.publishSnapshot(to: destination)
    #expect(repeated.revision == first.revision && repeated.sha256 == first.sha256)
    #expect(try Data(contentsOf: blob) == bytes)

    let green = try fixtureArtwork(red: false)
    try green.write(to: front, options: .atomic)
    let capture = try await database.publicationArtworkCapture()
    let staged = try SnapshotArtwork.prepare(json: capture.json, selectedFrontPaths: capture.selectedFrontPaths,
                                             store: ManagedArtworkStore(directory: artwork))
    let newDigest = try #require(staged.blobs.keys.first { $0 != reference.sha256 })
    let blocked = coverFolder.appending(path: newDigest + ".jpg")
    try files.createSymbolicLink(at: blocked, withDestinationURL: outside)
    let manifestURL = destination.appending(path: "manifest.json")
    let previousManifest = try Data(contentsOf: manifestURL)
    await #expect(throws: (any Error).self) { try await store.publishSnapshot(to: destination) }
    #expect(try Data(contentsOf: manifestURL) == previousManifest)
    #expect(try Data(contentsOf: outside) == red)
    #expect(try Data(contentsOf: blob) == bytes)

    try files.removeItem(at: blocked)
    let changed = try await store.publishSnapshot(to: destination)
    #expect(changed.revision == first.revision + 1)
    #expect(changed.sourceCatalogueRevision == first.sourceCatalogueRevision)
    #expect(changed.sha256 != first.sha256)
    #expect(try Data(contentsOf: front) == green)
}

@Test("Snapshot thumbnail retention follows retained catalogue references and preserves unknown entries")
func retainsSharedSnapshotArtwork() throws {
    let directory = FileManager.default.temporaryDirectory.appending(path: "SnapshotArtworkRetention-\(UUID())")
    let files = FileManager.default
    defer { try? files.removeItem(at: directory) }
    let coverFolder = directory.appending(path: SnapshotArtwork.directoryName)
    let expired = try fixtureArtwork(red: true)
    let shared = try fixtureArtwork(red: false)
    let expiredDigest = SnapshotPublisher.digest(expired)
    let sharedDigest = SnapshotPublisher.digest(shared)
    for revision in 1...4 {
        let data = revision == 1 ? expired : shared
        let digest = SnapshotPublisher.digest(data)
        let json = """
        {"format":"music-library-json","schemaVersion":10,"albums":[{"coverThumbnail":{"sha256":"\(digest)","byteCount":\(data.count)}}]}
        """
        let manifest = try SnapshotPublisher.publishCatalogue(json: json, revision: Int64(revision), to: directory, coverBlobs: [digest: data])
        try files.setAttributes([.modificationDate: Date(timeIntervalSince1970: Double(revision))],
                                ofItemAtPath: directory.appending(path: manifest.fileName).path)
    }
    let unrelated = coverFolder.appending(path: "notes.txt")
    try Data([7]).write(to: unrelated)
    let ambiguous = directory.appending(path: "catalogue-90.json")
    try Data("incomplete".utf8).write(to: ambiguous)
    let plainJSON = #"{"format":"music-library-json","schemaVersion":10,"albums":[]}"#
    _ = try SnapshotPublisher.publishCatalogue(json: plainJSON, revision: 5, to: directory)
    let expiredURL = coverFolder.appending(path: expiredDigest + ".jpg")
    #expect(files.fileExists(atPath: expiredURL.path))
    try files.removeItem(at: ambiguous)

    let link = coverFolder.appending(path: String(repeating: "a", count: 64) + ".jpg")
    try files.createSymbolicLink(at: link, withDestinationURL: unrelated)
    _ = try SnapshotPublisher.publishCatalogue(json: plainJSON, revision: 5, to: directory)
    #expect(!files.fileExists(atPath: expiredURL.path))
    #expect(files.fileExists(atPath: coverFolder.appending(path: sharedDigest + ".jpg").path))
    #expect(try Data(contentsOf: unrelated) == Data([7]))
    #expect(try files.destinationOfSymbolicLink(atPath: link.path) == unrelated.path)
}

private func seedArtworkAlbum(_ title: String, rootID: StorageRootID, database: MusicDatabase) async throws -> AlbumID {
    let batch = try await database.createImportBatch(storageRootID: rootID, sourceDescription: title)
    try await database.recordImportCandidate(batchID: batch.id, payload: .init(
        relativePath: "\(title)/one.flac", fileName: "one.flac", contentTypeIdentifier: "org.xiph.flac",
        fileSize: 1, modifiedAt: nil
    ))
    let candidate = try #require(await database.importCandidates(batchID: batch.id).first)
    try await database.saveEmbeddedMetadata(.init(title: "Track", albumTitle: title, artist: nil, albumArtist: nil,
                                                   discNumber: 1, trackNumber: 1, durationMilliseconds: nil, rawTags: [:]), for: candidate.id)
    try await database.rebuildImportReleaseProposals(batchID: batch.id, drafts: [
        .init(title: title, artist: nil, discCount: 1, confidence: 1, candidateIDs: [candidate.id])
    ])
    let proposal = try #require(await database.importReleaseProposals(batchID: batch.id).first)
    return try await database.confirmImportReleaseProposal(proposal.id)
}

private func fixtureArtwork(red: Bool) throws -> Data {
    let canvas = try #require(CGContext(data: nil, width: 640, height: 320, bitsPerComponent: 8, bytesPerRow: 0,
                                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
    canvas.setFillColor(red: red ? 1 : 0, green: red ? 0 : 1, blue: 0, alpha: 1)
    canvas.fill(CGRect(x: 0, y: 0, width: 640, height: 320))
    let image = try #require(canvas.makeImage())
    let data = NSMutableData()
    let encoder = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(encoder, image, [
        kCGImagePropertyOrientation: 6,
        kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 1.0, kCGImagePropertyGPSLatitudeRef: "N"]
    ] as CFDictionary)
    try #require(CGImageDestinationFinalize(encoder))
    return data as Data
}

private struct ArtworkFixturePayload: Decodable {
    struct Album: Decodable {
        struct Reference: Decodable, Equatable {
            let sha256: String
            let byteCount: Int
        }
        let title: String
        let coverThumbnail: Reference?
    }
    let albums: [Album]
}
