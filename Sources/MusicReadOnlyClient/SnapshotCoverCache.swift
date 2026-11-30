import Darwin
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum SnapshotCoverCache {
    private static let directoryName = "SnapshotCovers-v1"
    private static let maxThumbnailBytes = 64 * 1024
    private static let maxPublicationBytes = 64 * 1024 * 1024
    private static let maxThumbnailCount = 4_096
    private static let maxDimension = 320

    static func references(in catalogue: ReadOnlyCatalogue) throws -> [SnapshotCoverReference] {
        var references: [String: SnapshotCoverReference] = [:]
        var totalBytes = 0
        for album in catalogue.albums {
            guard let reference = album.coverThumbnail else { continue }
            guard isValid(reference) else { throw SnapshotClientError.invalidCoverReference }
            if let existing = references[reference.sha256] {
                guard existing == reference else { throw SnapshotClientError.invalidCoverReference }
                continue
            }
            totalBytes += reference.byteCount
            guard totalBytes <= maxPublicationBytes, references.count < maxThumbnailCount else {
                throw SnapshotClientError.invalidCoverReference
            }
            references[reference.sha256] = reference
        }
        return references.values.sorted { $0.sha256 < $1.sha256 }
    }

    static func areCached(_ references: [SnapshotCoverReference], in cache: URL) -> Bool {
        if references.isEmpty { return true }
        guard let directory = try? CoverDirectory(in: cache) else { return false }
        return references.allSatisfy { (try? directory.verifiedCover(for: $0)) != nil }
    }

    static func localData(for reference: SnapshotCoverReference, in cache: URL) -> Data? {
        guard isValid(reference), let directory = try? CoverDirectory(in: cache) else { return nil }
        return (try? directory.verifiedCover(for: reference))?.data
    }

    static func localImage(for reference: SnapshotCoverReference, in cache: URL) -> CGImage? {
        guard isValid(reference), let directory = try? CoverDirectory(in: cache) else { return nil }
        return (try? directory.verifiedCover(for: reference))?.image
    }

    static func activate(_ references: [SnapshotCoverReference], from source: URL, in cache: URL,
                         commit: () throws -> Void) throws {
        if references.isEmpty {
            try commit()
            (try? CoverDirectory(in: cache))?.prune(keeping: [])
            return
        }
        var local = try CoverDirectory(in: cache)
        var remote: CoverDirectory?
        // Stage the complete set of missing blobs before mutating the cache.
        // Reference preflight already bounds the aggregate allocation.
        var staged: [(SnapshotCoverReference, Data)] = []
        for reference in references {
            if let local, (try? local.verifiedCover(for: reference)) != nil { continue }
            if remote == nil { remote = try CoverDirectory(in: source) }
            guard let remote else { throw SnapshotClientError.invalidCoverData }
            staged.append((reference, try remote.verifiedCover(for: reference).data))
        }
        if local == nil { local = try CoverDirectory(in: cache, create: true) }
        guard let local else { throw SnapshotClientError.invalidCoverData }
        var newFiles: [String] = []
        do {
            for (reference, bytes) in staged {
                let name = fileName(reference)
                if try local.install(bytes, named: name) { newFiles.append(name) }
            }
            try commit()
        } catch {
            // Existing entries were skipped or repaired with their original
            // verified bytes. Roll back only files created by this attempt.
            for name in newFiles { local.removeRegularFile(named: name) }
            throw error
        }
        local.prune(keeping: Set(references.map(fileName)))
    }

    private static func fileName(_ reference: SnapshotCoverReference) -> String { reference.sha256 + ".jpg" }

    private static func isValid(_ reference: SnapshotCoverReference) -> Bool {
        isDigest(reference.sha256) && (1...maxThumbnailBytes).contains(reference.byteCount)
    }

    private static func isDigest(_ value: String) -> Bool {
        value.utf8.count == 64 && value.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
    }

    private final class CoverDirectory {
        private let fd: Int32
        private let path: String

        init?(in directory: URL, create: Bool = false) throws {
            guard directory.isFileURL, !directory.path.utf8.contains(0) else { throw SnapshotClientError.unsafeFileName }
            guard let resolved = realpath(directory.path, nil) else {
                if errno == ENOENT, !create { return nil }
                throw Self.posixError()
            }
            defer { free(resolved) }
            let canonical = String(cString: resolved)
            let parent = open(canonical, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY | O_CLOEXEC)
            guard parent >= 0 else { throw Self.posixError() }
            defer { close(parent) }

            let flags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
            var covers = openat(parent, directoryName, flags)
            if covers < 0, errno == ENOENT {
                guard create else { return nil }
                guard mkdirat(parent, directoryName, 0o755) == 0 || errno == EEXIST else { throw Self.posixError() }
                covers = openat(parent, directoryName, flags)
            }
            guard covers >= 0 else { throw Self.posixError() }
            fd = covers
            path = canonical + "/" + directoryName
        }

        deinit { close(fd) }

        func verifiedCover(for reference: SnapshotCoverReference) throws -> (data: Data, image: CGImage) {
            let descriptor = openat(fd, fileName(reference), O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC)
            guard descriptor >= 0 else { throw Self.posixError() }
            let file = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
            var metadata = stat()
            guard fstat(descriptor, &metadata) == 0 else { throw Self.posixError() }
            guard metadata.st_mode & S_IFMT == S_IFREG, metadata.st_size == reference.byteCount else {
                throw SnapshotClientError.invalidCoverData
            }
            var data = Data()
            while data.count <= reference.byteCount,
                  let chunk = try file.read(upToCount: reference.byteCount + 1 - data.count), !chunk.isEmpty {
                data.append(chunk)
            }
            guard data.count == reference.byteCount, SnapshotClient.digest(data) == reference.sha256,
                  let image = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
                  CGImageSourceGetType(image) == UTType.jpeg.identifier as CFString,
                  let properties = CGImageSourceCopyPropertiesAtIndex(image, 0, nil) as? [CFString: Any],
                  let width = properties[kCGImagePropertyPixelWidth] as? Int, (1...maxDimension).contains(width),
                  let height = properties[kCGImagePropertyPixelHeight] as? Int, (1...maxDimension).contains(height),
                  let decoded = CGImageSourceCreateImageAtIndex(image, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary),
                  CGImageSourceGetStatusAtIndex(image, 0) == .statusComplete
            else { throw SnapshotClientError.invalidCoverData }
            return (data, decoded)
        }

        func install(_ data: Data, named name: String) throws -> Bool {
            let temporary = ".thumbnail-\(UUID()).tmp"
            let descriptor = openat(fd, temporary, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
            guard descriptor >= 0 else { throw Self.posixError() }
            defer { unlinkat(fd, temporary, 0) }
            let file = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
            try file.write(contentsOf: data)
            try file.close()
            let existing = try kind(of: name)
            if let existing, existing != S_IFREG { throw SnapshotClientError.unsafeFileName }
            guard renameat(fd, temporary, fd, name) == 0 else { throw Self.posixError() }
            return existing == nil
        }

        func prune(keeping active: Set<String>) {
            guard let entries = try? FileManager.default.contentsOfDirectory(atPath: path) else { return }
            for name in entries where name.hasSuffix(".jpg") && !active.contains(name) {
                if isDigest(String(name.dropLast(4))) { removeRegularFile(named: name) }
            }
        }

        func removeRegularFile(named name: String) {
            guard (try? kind(of: name)) == S_IFREG else { return }
            unlinkat(fd, name, 0)
        }

        private func kind(of name: String) throws -> mode_t? {
            var metadata = stat()
            if fstatat(fd, name, &metadata, AT_SYMLINK_NOFOLLOW) == 0 {
                return metadata.st_mode & S_IFMT
            }
            if errno == ENOENT { return nil }
            throw Self.posixError()
        }

        private static func posixError() -> POSIXError { POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
    }
}
