import Foundation

public struct SMBRootMapping: Codable, Equatable, Sendable {
    public let publishedRootID: String
    public let localURL: URL
    public let bookmarkData: Data?

    public init(publishedRootID: String, localURL: URL, bookmarkData: Data? = nil) {
        self.publishedRootID = publishedRootID
        self.localURL = localURL
        self.bookmarkData = bookmarkData
    }

    public func resolvedURL() throws -> URL {
        guard let bookmarkData else { return localURL }
        var stale = false
        return try URL(resolvingBookmarkData: bookmarkData, options: .withoutUI, bookmarkDataIsStale: &stale)
    }

    public func checkAvailability() -> SMBRootAvailability {
        guard let directory = try? resolvedURL(), directory.isFileURL else { return .offline }
        let access = directory.startAccessingSecurityScopedResource()
        defer { if access { directory.stopAccessingSecurityScopedResource() } }
        // A legacy mapping can reuse a URL whose resource values are cached.
        // Check the filesystem on every retry so a disconnected root goes offline.
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: directory.path, isDirectory: &isDirectory),
              isDirectory.boolValue else { return .offline }
        return .available(directory)
    }

    public static func checkAvailability(of mappings: [Self]) -> [String: SMBRootAvailability] {
        Dictionary(mappings.map { ($0.publishedRootID, $0.checkAvailability()) }, uniquingKeysWith: { first, _ in first })
    }
}

public enum SMBRootAvailability: Equatable, Sendable {
    case checking
    case available(URL)
    case offline
}

public final class SMBRootMappingStore {
    private let url: URL

    public init(url: URL) { self.url = url }

    public func mappings() throws -> [SMBRootMapping] {
        guard FileManager.default.fileExists(atPath: url.path) else { return [] }
        return try JSONDecoder().decode([SMBRootMapping].self, from: Data(contentsOf: url))
    }

    public func set(_ mapping: SMBRootMapping) throws {
        var values = try mappings()
        values.removeAll { $0.publishedRootID == mapping.publishedRootID }
        values.append(mapping)
        try persist(values)
    }

    public func set(publishedRootID: String, selectedDirectory: URL) throws {
        let access = selectedDirectory.startAccessingSecurityScopedResource()
        defer { if access { selectedDirectory.stopAccessingSecurityScopedResource() } }
        guard try selectedDirectory.resourceValues(forKeys: [.isDirectoryKey]).isDirectory == true else {
            throw CocoaError(.fileReadUnknown, userInfo: [NSURLErrorKey: selectedDirectory])
        }
        let bookmark = try selectedDirectory.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil)
        try set(.init(publishedRootID: publishedRootID, localURL: selectedDirectory, bookmarkData: bookmark))
    }

    public func remove(publishedRootID: String) throws {
        try persist(try mappings().filter { $0.publishedRootID != publishedRootID })
    }

    private func persist(_ values: [SMBRootMapping]) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(values).write(to: url, options: .atomic)
    }
}
