import Foundation

public final class SnapshotSourceStore: Sendable {
    private static let writeLock = NSLock()
    private let url: URL

    public init(url: URL) { self.url = url }

    public func selectedDirectory() throws -> URL? {
        let bookmarkData: Data
        do {
            bookmarkData = try Data(contentsOf: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return nil
        }
        var stale = false
        let directory = try URL(resolvingBookmarkData: bookmarkData, options: .withoutUI, bookmarkDataIsStale: &stale)
        let access = directory.startAccessingSecurityScopedResource()
        defer { if access { directory.stopAccessingSecurityScopedResource() } }
        try Self.requireDirectory(directory)

        if stale, let renewed = try? Self.bookmark(for: directory) {
            Self.writeLock.withLock {
                // Resolution can overlap a new selection or a clear.
                guard (try? Data(contentsOf: url)) == bookmarkData else { return }
                try? renewed.write(to: url, options: .atomic)
            }
        }
        return directory
    }

    public func set(selectedDirectory: URL) throws {
        let access = selectedDirectory.startAccessingSecurityScopedResource()
        defer { if access { selectedDirectory.stopAccessingSecurityScopedResource() } }
        try Self.requireDirectory(selectedDirectory)
        let bookmark = try Self.bookmark(for: selectedDirectory)
        try Self.writeLock.withLock {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try bookmark.write(to: url, options: .atomic)
        }
    }

    public func clear() throws {
        try Self.writeLock.withLock {
            guard FileManager.default.fileExists(atPath: url.path) else { return }
            try FileManager.default.removeItem(at: url)
        }
    }

    private static func requireDirectory(_ directory: URL) throws {
        guard try directory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else {
            throw CocoaError(.fileReadUnknown, userInfo: [NSURLErrorKey: directory])
        }
    }

    private static func bookmark(for directory: URL) throws -> Data {
        try directory.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
    }
}
