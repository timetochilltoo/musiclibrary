import Darwin
import Foundation
import ImageIO
import MusicDomain
import UniformTypeIdentifiers

struct SnapshotArtwork: Sendable {
    static let directoryName = "SnapshotCovers-v1"
    static let maxThumbnailBytes = 64 * 1024
    static let maxPublicationBytes = 64 * 1024 * 1024
    static let maxThumbnailCount = 4_096
    static let maxThumbnailDimension = 320

    let json: String
    let blobs: [String: Data]

    static func prepare(json: String, selectedFrontPaths: [AlbumID: String], store: ManagedArtworkStore?) throws -> Self {
        guard let store, !selectedFrontPaths.isEmpty,
              let attributes = try? store.directory.resourceValues(forKeys: [.isDirectoryKey, .isSymbolicLinkKey]),
              attributes.isDirectory == true, attributes.isSymbolicLink == false,
              let root = RegisteredPathSecurity.canonicalPath(store.directory.path)
        else { return .init(json: json, blobs: [:]) }
        var references: [String: [String: Any]] = [:]
        var blobs: [String: Data] = [:]
        var totalBytes = 0
        for (id, path) in selectedFrontPaths.sorted(by: { $0.key.description < $1.key.description }) {
            guard path.hasPrefix("/"), !path.utf8.contains(0) else { continue }
            let source = URL(fileURLWithPath: path).standardizedFileURL
            let parent = source.deletingLastPathComponent().path
            // ManagedArtworkStore creates flat copies. Only read direct
            // children of that store, and never follow a linked cover.
            guard parent == store.directory.standardizedFileURL.path || parent == root,
                  let data = autoreleasepool(invoking: { thumbnail(at: root + "/" + source.lastPathComponent) })
            else { continue }
            let digest = SnapshotPublisher.digest(data)
            if blobs[digest] == nil {
                guard blobs.count < maxThumbnailCount, totalBytes + data.count <= maxPublicationBytes else { continue }
                blobs[digest] = data
                totalBytes += data.count
            }
            references[id.description] = ["sha256": digest, "byteCount": data.count]
        }
        guard !references.isEmpty else { return .init(json: json, blobs: [:]) }
        guard var catalogue = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any],
              var albums = catalogue["albums"] as? [[String: Any]] else { throw CocoaError(.fileReadCorruptFile) }
        for index in albums.indices {
            if let id = albums[index]["id"] as? String, let reference = references[id] {
                albums[index]["coverThumbnail"] = reference
            }
        }
        catalogue["albums"] = albums
        let data = try JSONSerialization.data(withJSONObject: catalogue, options: [.prettyPrinted, .sortedKeys])
        return .init(json: String(decoding: data, as: UTF8.self), blobs: blobs)
    }

    private static func thumbnail(at path: String) -> Data? {
        let inputLimit = 32 * 1024 * 1024
        let fd = open(path, O_RDONLY | O_NOFOLLOW_ANY | O_NONBLOCK | O_CLOEXEC)
        guard fd >= 0, let file = try? regularFile(fd, maximumBytes: inputLimit),
              let data = try? read(file, limit: inputLimit), data.count <= inputLimit,
              let image = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int, width > 0,
              let height = properties[kCGImagePropertyPixelHeight] as? Int, height > 0,
              width <= 64_000_000 / height,
              let pixels = CGImageSourceCreateThumbnailAtIndex(image, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: maxThumbnailDimension
              ] as CFDictionary) else { return nil }
        for quality in [0.8, 0.6, 0.4] {
            let output = NSMutableData()
            guard let encoder = CGImageDestinationCreateWithData(output, UTType.jpeg.identifier as CFString, 1, nil) else {
                return nil
            }
            CGImageDestinationAddImage(encoder, pixels, [kCGImageDestinationLossyCompressionQuality: quality] as CFDictionary)
            if CGImageDestinationFinalize(encoder), output.length <= maxThumbnailBytes {
                return output as Data
            }
        }
        return nil
    }

    static func isDigest(_ value: String) -> Bool {
        value.utf8.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    private static func regularFile(_ fd: Int32, maximumBytes: Int? = nil) throws -> FileHandle {
        guard fd >= 0 else { throw posixError() }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        var metadata = stat()
        guard fstat(fd, &metadata) == 0 else { throw posixError() }
        guard metadata.st_mode & S_IFMT == S_IFREG else { throw CocoaError(.fileReadUnknown) }
        if let maximumBytes, metadata.st_size > maximumBytes { throw CocoaError(.fileReadTooLarge) }
        return handle
    }

    static func read(_ file: FileHandle, limit: Int) throws -> Data {
        var bytes = Data()
        while bytes.count <= limit,
              let chunk = try file.read(upToCount: min(256 * 1024, limit + 1 - bytes.count)), !chunk.isEmpty {
            bytes.append(chunk)
        }
        return bytes
    }

    static func posixError() -> POSIXError { POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
}

extension SnapshotArtwork {
    static func isCatalogueName(_ name: String) -> Bool {
        name.range(of: #"\Acatalogue-[0-9]+\.json\z"#, options: .regularExpression) != nil
    }

    static func install(_ blobs: [String: Data], beside catalogueDirectory: URL) throws {
        guard !blobs.isEmpty else { return }
        let directory = try coverDirectory(beside: catalogueDirectory)
        let fd = try openDirectory(directory, create: true)
        defer { close(fd) }
        for (digest, data) in blobs.sorted(by: { $0.key < $1.key }) {
            guard isDigest(digest), (1...maxThumbnailBytes).contains(data.count) else {
                throw CocoaError(.fileWriteInvalidFileName)
            }
            let name = digest + ".jpg"
            if let kind = try fileKind(name, in: fd) {
                guard kind == S_IFREG else { throw CocoaError(.fileWriteInvalidFileName) }
                let existing = try regularFile(openat(fd, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC))
                let bytes = try read(existing, limit: data.count)
                if bytes.count == data.count, SnapshotPublisher.digest(bytes) == digest { continue }
            }
            try install(data, digest: digest, name: name, in: fd)
        }
    }

    private static func install(_ data: Data, digest: String, name: String, in folder: Int32) throws {
        let temporary = ".thumbnail-\(UUID()).tmp"
        let fd = openat(folder, temporary, O_RDWR | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o644)
        guard fd >= 0 else { throw posixError() }
        defer { unlinkat(folder, temporary, 0) }
        let written = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        try written.write(contentsOf: data)
        try written.seek(toOffset: 0)
        let staged = try read(written, limit: data.count)
        guard staged.count == data.count, SnapshotPublisher.digest(staged) == digest else {
            throw CocoaError(.fileWriteUnknown)
        }
        try written.close()
        if let kind = try fileKind(name, in: folder), kind != S_IFREG {
            throw CocoaError(.fileWriteInvalidFileName)
        }
        guard renameat(folder, temporary, folder, name) == 0 else { throw posixError() }
    }

    static func prune(beside catalogueDirectory: URL) {
        guard let directory = try? coverDirectory(beside: catalogueDirectory),
              let fd = try? openDirectory(directory, create: false) else { return }
        defer { close(fd) }
        let root = directory.deletingLastPathComponent()
        guard let retained = try? retainedDigests(in: root),
              let names = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else { return }
        for name in names where name.hasSuffix(".jpg") {
            let digest = String(name.dropLast(4))
            guard isDigest(digest), !retained.contains(digest),
                  (try? fileKind(name, in: fd)) == S_IFREG else { continue }
            unlinkat(fd, name, 0)
        }
    }

    private static func retainedDigests(in directory: URL) throws -> Set<String> {
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.path).filter(isCatalogueName)
        guard !names.isEmpty else { throw CocoaError(.fileReadCorruptFile) }
        let fd = try openDirectory(directory, create: false)
        defer { close(fd) }
        var retained: Set<String> = []
        for name in names {
            let file = try regularFile(openat(fd, name, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC))
            let payload = try JSONDecoder().decode(CoverIndex.self, from: file.readToEnd() ?? Data())
            guard payload.format == "music-library-json", (1...10).contains(payload.schemaVersion) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            var counts: [String: Int] = [:]
            var total = 0
            for reference in payload.albums.compactMap(\.coverThumbnail) {
                guard isDigest(reference.sha256), (1...maxThumbnailBytes).contains(reference.byteCount) else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                if let count = counts[reference.sha256] {
                    guard count == reference.byteCount else { throw CocoaError(.fileReadCorruptFile) }
                } else {
                    total += reference.byteCount
                    counts[reference.sha256] = reference.byteCount
                    guard total <= maxPublicationBytes, counts.count <= maxThumbnailCount else {
                        throw CocoaError(.fileReadCorruptFile)
                    }
                }
            }
            retained.formUnion(counts.keys)
        }
        return retained
    }

    private static func coverDirectory(beside directory: URL) throws -> URL {
        guard let path = RegisteredPathSecurity.canonicalPath(directory.path) else { throw posixError() }
        return URL(fileURLWithPath: path, isDirectory: true).appending(path: directoryName, directoryHint: .isDirectory)
    }

    private static func openDirectory(_ directory: URL, create: Bool) throws -> Int32 {
        let flags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC
        var fd = open(directory.path, flags)
        if fd < 0, errno == ENOENT, create {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
            fd = open(directory.path, flags)
        }
        guard fd >= 0 else { throw posixError() }
        return fd
    }

    private static func fileKind(_ name: String, in folder: Int32) throws -> mode_t? {
        var metadata = stat()
        if fstatat(folder, name, &metadata, AT_SYMLINK_NOFOLLOW) == 0 {
            return metadata.st_mode & S_IFMT
        }
        if errno == ENOENT { return nil }
        throw posixError()
    }

    private struct CoverIndex: Decodable {
        struct Album: Decodable {
            struct Reference: Decodable {
                let sha256: String
                let byteCount: Int
            }
            let coverThumbnail: Reference?
        }
        let format: String
        let schemaVersion: Int
        let albums: [Album]
    }
}
