import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import MusicReadOnlyClient

@Test("A snapshot reuses verified covers offline and prunes only obsolete regular thumbnails")
func reusesAndPrunesSnapshotCovers() throws {
    let fixture = CoverFixture()
    defer { fixture.cleanUp() }
    let red = try fixtureCover(red: true)
    let green = try fixtureCover(red: false)
    let first = coverReference(red)
    let second = coverReference(green)
    try fixture.writeBlob(red, for: first)
    try fixture.writeBlob(green, for: second)
    try fixture.publish([first], revision: 1)
    #expect(try fixture.client.update(from: fixture.source))
    try FileManager.default.removeItem(at: fixture.blob(for: first, in: fixture.source))
    try fixture.publish([first, second, first], revision: 2)
    #expect(try fixture.client.update(from: fixture.source))
    #expect(fixture.client.localCoverData(for: first) == red)
    #expect(fixture.client.localCoverData(for: second) == green)
    let image = try #require(fixture.client.localCoverImage(for: second))
    #expect(image.width == 48 && image.height == 48)

    let notes = fixture.cache.appending(path: "SnapshotCovers-v1/notes.txt")
    try Data([7]).write(to: notes)
    let link = fixture.cache.appending(path: "SnapshotCovers-v1/\(String(repeating: "a", count: 64)).jpg")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: notes)
    try fixture.publish([second], revision: 3)
    #expect(try fixture.client.update(from: fixture.source))
    #expect(fixture.client.localCoverData(for: first) == nil)
    #expect(fixture.client.localCoverData(for: second) == green)
    #expect(try Data(contentsOf: notes) == Data([7]))
    #expect(try FileManager.default.destinationOfSymbolicLink(atPath: link.path) == notes.path)
    try fixture.publish([nil], revision: 4)
    #expect(try fixture.client.update(from: fixture.source))
    #expect(fixture.client.localCoverData(for: second) == nil)
    #expect(try fixture.client.localCatalogue()?.albums.first?.coverThumbnail == nil)
}

@Test("Explicit refresh repairs the current publication without blocking offline catalogue reads",
      arguments: [false, true])
func repairsCurrentSnapshotCover(corruptLocal: Bool) throws {
    let fixture = CoverFixture()
    defer { fixture.cleanUp() }
    let jpeg = try fixtureCover(red: true)
    let reference = coverReference(jpeg)
    try fixture.writeBlob(jpeg, for: reference)
    try fixture.publish([reference], revision: 2)
    #expect(try fixture.client.update(from: fixture.source))
    let manifestURL = fixture.cache.appending(path: "manifest.json")
    let before = try Data(contentsOf: manifestURL)
    let local = fixture.blob(for: reference, in: fixture.cache)
    if corruptLocal {
        try Data([0]).write(to: local)
    } else {
        try FileManager.default.removeItem(at: local)
    }
    #expect(fixture.client.localCoverData(for: reference) == nil)
    #expect(fixture.client.localCoverImage(for: reference) == nil)
    #expect(try fixture.client.localCatalogue()?.catalogueRevision == 2)
    #expect(try !fixture.client.sourceManifestIsNewer(from: fixture.source))

    try fixture.writeBlob(Data([0]), for: reference)
    #expect(throws: SnapshotClientError.invalidCoverData) { try fixture.client.update(from: fixture.source) }
    #expect(try Data(contentsOf: manifestURL) == before)
    #expect(try fixture.client.localCatalogue()?.catalogueRevision == 2)

    try fixture.writeBlob(jpeg, for: reference)
    #expect(try fixture.client.update(from: fixture.source))
    #expect(fixture.client.localCoverData(for: reference) == jpeg)
    #expect(try !fixture.client.update(from: fixture.source))
}

enum BadCover: CaseIterable {
    case invalidDigest, conflictingCount, exceedsByteBudget, exceedsFileBudget
    case wrongLength, wrongDigest, wrongFormat, tooWide, missing, linkedFile, linkedDirectory
}

@Test("Thumbnail validation refuses unsafe or invalid replacements while preserving the verified snapshot",
      arguments: BadCover.allCases)
func rejectsInvalidSnapshotCover(bad: BadCover) throws {
    let fixture = CoverFixture()
    defer { fixture.cleanUp() }
    let old = try fixtureCover(red: true)
    let active = coverReference(old)
    try fixture.writeBlob(old, for: active)
    try fixture.publish([active], revision: 1)
    #expect(try fixture.client.update(from: fixture.source))
    let manifest = fixture.cache.appending(path: "manifest.json")
    let before = try Data(contentsOf: manifest)

    let new = try fixtureCover(red: false)
    let reference = coverReference(new)
    let refs: [SnapshotCoverReference]
    switch bad {
    case .invalidDigest:
        refs = [.init(sha256: "../outside", byteCount: 12)]
    case .conflictingCount:
        refs = [reference, .init(sha256: reference.sha256, byteCount: reference.byteCount + 1)]
    case .exceedsByteBudget, .exceedsFileBudget:
        let count = bad == .exceedsByteBudget ? 1_025 : 4_097
        refs = (1...count).map {
            .init(sha256: String(format: "%064x", $0), byteCount: bad == .exceedsByteBudget ? 64 * 1024 : 1)
        }
    case .wrongLength:
        refs = [reference]
        try fixture.writeBlob(new + Data([0]), for: reference)
    case .wrongDigest:
        refs = [reference]
        try fixture.writeBlob(Data(repeating: 0, count: reference.byteCount), for: reference)
    case .wrongFormat, .tooWide:
        let invalid = try fixtureCover(red: false, width: bad == .tooWide ? 321 : 48,
                                       type: bad == .wrongFormat ? .png : .jpeg)
        refs = [coverReference(invalid)]
        try fixture.writeBlob(invalid, for: refs[0])
    case .missing:
        refs = [reference]
    case .linkedFile:
        refs = [reference]
        let outside = fixture.root.appending(path: "outside.jpg")
        try new.write(to: outside)
        try FileManager.default.createSymbolicLink(at: fixture.blob(for: reference, in: fixture.source), withDestinationURL: outside)
    case .linkedDirectory:
        refs = [reference]
        let folder = fixture.blob(for: active, in: fixture.source).deletingLastPathComponent()
        let outside = fixture.root.appending(path: "OtherFolder")
        try FileManager.default.moveItem(at: folder, to: outside)
        try new.write(to: outside.appending(path: reference.sha256 + ".jpg"))
        try FileManager.default.createSymbolicLink(at: folder, withDestinationURL: outside)
    }
    try fixture.publish(refs, revision: 2)
    #expect(throws: (any Error).self) { try fixture.client.update(from: fixture.source) }
    #expect(try Data(contentsOf: manifest) == before)
    #expect(try fixture.client.localCatalogue()?.catalogueRevision == 1)
    #expect(fixture.client.localCoverData(for: active) == old)
}

@Test("A failed local activation discards newly installed cover files")
func rollsBackUnactivatedSnapshotCovers() throws {
    let fixture = CoverFixture()
    defer { fixture.cleanUp() }
    let jpeg = try fixtureCover(red: true)
    let reference = coverReference(jpeg)
    try fixture.writeBlob(jpeg, for: reference)
    try FileManager.default.createDirectory(at: fixture.cache, withIntermediateDirectories: true)
    #expect(throws: CocoaError.self) {
        try SnapshotCoverCache.activate([reference], from: fixture.source, in: fixture.cache) {
            throw CocoaError(.fileWriteVolumeReadOnly)
        }
    }
    #expect(fixture.client.localCoverData(for: reference) == nil)
    #expect(try fixture.client.localCatalogue() == nil)
}

private struct CoverFixture {
    let root = FileManager.default.temporaryDirectory.appending(path: "SnapshotCovers-\(UUID())")
    var source: URL { root.appending(path: "Source") }
    var cache: URL { root.appending(path: "Cache") }
    var client: SnapshotClient { SnapshotClient(cacheDirectory: cache) }

    func cleanUp() { try? FileManager.default.removeItem(at: root) }

    func blob(for reference: SnapshotCoverReference, in directory: URL) -> URL {
        directory.appending(path: "SnapshotCovers-v1/\(reference.sha256).jpg")
    }

    func writeBlob(_ bytes: Data, for reference: SnapshotCoverReference) throws {
        let file = blob(for: reference, in: source)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try bytes.write(to: file)
    }

    func publish(_ covers: [SnapshotCoverReference?], revision: Int64) throws {
        try FileManager.default.createDirectory(at: source, withIntermediateDirectories: true)
        let catalogue = ReadOnlyCatalogue(
            format: "music-library-json", schemaVersion: 10, catalogueRevision: revision,
            albums: covers.enumerated().map { offset, cover in
                .init(id: "album-\(offset)", title: "Fixture album", hasCD: false, hasDigital: true, coverThumbnail: cover)
            }
        )
        let data = try JSONEncoder().encode(catalogue)
        let name = "catalogue-\(revision).json"
        let manifest = ReadOnlySnapshotManifest(format: "music-library-snapshot-json-v1", revision: revision,
                                                fileName: name, sha256: SnapshotClient.digest(data))
        try data.write(to: source.appending(path: name))
        try JSONEncoder().encode(manifest).write(to: source.appending(path: "manifest.json"))
    }
}

private func coverReference(_ data: Data) -> SnapshotCoverReference {
    .init(sha256: SnapshotClient.digest(data), byteCount: data.count)
}

private func fixtureCover(red: Bool, width: Int = 48, type: UTType = .jpeg) throws -> Data {
    let canvas = try #require(CGContext(data: nil, width: width, height: 48, bitsPerComponent: 8, bytesPerRow: 0,
                                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
    canvas.setFillColor(red: red ? 1 : 0, green: red ? 0 : 1, blue: 0, alpha: 1)
    canvas.fill(CGRect(x: 0, y: 0, width: width, height: 48))
    let image = try #require(canvas.makeImage())
    let bytes = NSMutableData()
    let encoder = try #require(CGImageDestinationCreateWithData(bytes, type.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(encoder, image, nil)
    try #require(CGImageDestinationFinalize(encoder))
    return bytes as Data
}
