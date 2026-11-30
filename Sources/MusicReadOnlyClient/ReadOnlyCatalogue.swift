import Foundation

public struct ReadOnlyCatalogue: Codable, Equatable, Sendable {
    public static let maximumSupportedSchemaVersion = 10
    public let format: String
    public let schemaVersion: Int
    public let catalogueRevision: Int64
    public let albums: [ReadOnlyAlbum]
    public let playbackRoots: [ReadOnlyPlaybackRoot]

    public init(
        format: String, schemaVersion: Int, catalogueRevision: Int64, albums: [ReadOnlyAlbum],
        playbackRoots: [ReadOnlyPlaybackRoot]? = nil
    ) {
        self.format = format
        self.schemaVersion = schemaVersion
        self.catalogueRevision = catalogueRevision
        self.albums = albums
        if let playbackRoots {
            var listed = Set<String>()
            self.playbackRoots = playbackRoots.filter { !$0.id.isEmpty && listed.insert($0.id).inserted }
        } else {
            var ids = Set<String>()
            for album in albums {
                for disc in album.discs {
                    for track in disc.tracks {
                        for asset in track.assets where !asset.storageRootID.isEmpty { ids.insert(asset.storageRootID) }
                    }
                }
            }
            self.playbackRoots = ids.sorted().map { ReadOnlyPlaybackRoot(id: $0) }
        }
    }

    private enum CodingKeys: String, CodingKey { case format, schemaVersion, catalogueRevision, albums, playbackRoots }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(
            format: values.decode(String.self, forKey: .format),
            schemaVersion: values.decode(Int.self, forKey: .schemaVersion),
            catalogueRevision: values.decode(Int64.self, forKey: .catalogueRevision),
            albums: values.decode([ReadOnlyAlbum].self, forKey: .albums),
            playbackRoots: values.decodeIfPresent([ReadOnlyPlaybackRoot].self, forKey: .playbackRoots)
        )
    }
}

public struct ReadOnlyPlaybackRoot: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let displayName: String?

    public init(id: String, displayName: String? = nil) {
        self.id = id
        self.displayName = displayName
    }
}

public struct SnapshotCoverReference: Codable, Equatable, Sendable {
    public let sha256: String
    public let byteCount: Int

    public init(sha256: String, byteCount: Int) {
        self.sha256 = sha256
        self.byteCount = byteCount
    }
}

public struct ReadOnlyAlbum: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let albumArtist: String?
    public let editionLabel: String?
    public let releaseYear: Int?
    public let catalogueNumber: String?
    public let rating: Int?
    public let hasCD: Bool
    public let hasDigital: Bool
    public let discs: [ReadOnlyDisc]
    public let coverThumbnail: SnapshotCoverReference?

    public init(id: String, title: String, editionLabel: String? = nil, releaseYear: Int? = nil, catalogueNumber: String? = nil, rating: Int? = nil, hasCD: Bool, hasDigital: Bool, discs: [ReadOnlyDisc] = [], albumArtist: String? = nil, coverThumbnail: SnapshotCoverReference? = nil) {
        self.id = id
        self.title = title
        self.albumArtist = albumArtist
        self.editionLabel = editionLabel
        self.releaseYear = releaseYear
        self.catalogueNumber = catalogueNumber
        self.rating = rating
        self.hasCD = hasCD
        self.hasDigital = hasDigital
        self.discs = discs
        self.coverThumbnail = coverThumbnail
    }

    public var displayTitle: String {
        guard let editionLabel, !editionLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return title }
        return "\(title) — \(editionLabel)"
    }

    public func matches(_ term: String) -> Bool {
        let normalized = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !normalized.isEmpty else { return true }
        return [title, albumArtist, editionLabel, catalogueNumber].compactMap { $0 }.contains { $0.localizedCaseInsensitiveContains(normalized) }
    }
}

public struct ReadOnlyDisc: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let number: Int
    public let title: String?
    public let tracks: [ReadOnlyTrack]

    public init(id: String, number: Int, title: String? = nil, tracks: [ReadOnlyTrack] = []) {
        self.id = id
        self.number = number
        self.title = title
        self.tracks = tracks
    }
}

public struct ReadOnlyTrack: Codable, Equatable, Identifiable, Sendable {
    public let id: String
    public let number: Int
    public let title: String
    public let durationMilliseconds: Int?
    public let rating: Int?
    public let assets: [ReadOnlyDigitalAsset]

    public init(id: String, number: Int, title: String, durationMilliseconds: Int? = nil, rating: Int? = nil, assets: [ReadOnlyDigitalAsset] = []) {
        self.id = id
        self.number = number
        self.title = title
        self.durationMilliseconds = durationMilliseconds
        self.rating = rating
        self.assets = assets
    }
}

public struct ReadOnlyDigitalAsset: Codable, Equatable, Sendable {
    public let storageRootID: String
    public let relativePath: String
    public let availability: String

    public init(storageRootID: String, relativePath: String, availability: String) {
        self.storageRootID = storageRootID
        self.relativePath = relativePath
        self.availability = availability
    }
}

public enum ReadOnlyAssetResolution: Equatable, Sendable {
    case mapped(URL)
    case unmappedRoot
    case checkingRoot
    case offlineRoot
    case unavailable(String)
    case unsafeRelativePath
}

public extension ReadOnlyDigitalAsset {
    func resolve(using mappings: [SMBRootMapping]) -> ReadOnlyAssetResolution {
        resolve {
            guard let mapping = mappings.first(where: { $0.publishedRootID == storageRootID }) else { return nil }
            guard let root = try? mapping.resolvedURL() else { return .offline }
            return .available(root)
        }
    }

    func resolve(using roots: [String: SMBRootAvailability]) -> ReadOnlyAssetResolution {
        resolve { roots[storageRootID] }
    }

    private func resolve(rootAvailability: () -> SMBRootAvailability?) -> ReadOnlyAssetResolution {
        guard availability == "available" else { return .unavailable(availability) }
        let components = relativePath.split(separator: "/")
        guard !relativePath.hasPrefix("/"), !components.isEmpty,
              !components.contains("..") else { return .unsafeRelativePath }
        return switch rootAvailability() {
        case .available(let root): .mapped(root.appending(path: relativePath))
        case .offline: .offlineRoot
        case .checking: .checkingRoot
        case nil: .unmappedRoot
        }
    }
}

public extension ReadOnlyTrack {
    func playableURL(using mappings: [SMBRootMapping]) -> URL? {
        for asset in assets {
            if case .mapped(let url) = asset.resolve(using: mappings) { return url }
        }
        return nil
    }
}
