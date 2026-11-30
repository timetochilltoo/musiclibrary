import Foundation
import SQLite3
import MusicDomain
import CryptoKit

public enum DatabaseError: Error, Equatable, LocalizedError, Sendable {
    case sqlite(message: String)
    case notFound(String)
    case invalidIdentifier(String)
    case invalidOperation(String)

    public var errorDescription: String? {
        switch self {
        case .sqlite(let message): message
        case .notFound(let item): "\(item) was not found."
        case .invalidIdentifier(let value): "Invalid identifier: \(value)."
        case .invalidOperation(let message): message
        }
    }
}

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

private final class SQLiteHandle: @unchecked Sendable {
    private(set) var pointer: OpaquePointer?

    init(_ pointer: OpaquePointer) {
        self.pointer = pointer
    }

    func close() throws {
        guard let pointer else { return }
        guard sqlite3_close(pointer) == SQLITE_OK else {
            throw DatabaseError.sqlite(message: "SQLite could not close the catalogue: \(String(cString: sqlite3_errmsg(pointer)))")
        }
        self.pointer = nil
    }

    deinit {
        sqlite3_close_v2(pointer)
    }
}

public actor MusicDatabase {
    private let connectionHandle: SQLiteHandle
    private var connection: OpaquePointer {
        get throws {
            guard let pointer = connectionHandle.pointer else {
                throw DatabaseError.invalidOperation("This catalogue connection is closed.")
            }
            return pointer
        }
    }

    private struct RevisionChange {
        let entityType: String
        let entityID: String
        let fieldName: String
        let oldValue: String?
        let newValue: String?
        let source: String
    }

    private struct ImportedAttachmentCandidate {
        let id: ImportCandidateID
        let payload: ImportCandidatePayload
        let metadata: EmbeddedMetadataPayload

        var discNumber: Int { max(1, metadata.discNumber ?? 1) }
        var preferredTrackNumber: Int? {
            guard let number = metadata.trackNumber, number > 0 else { return nil }
            return number
        }
        var title: String { metadata.title ?? payload.fileName }
    }

    private struct CatalogueAttachmentTrack {
        let discNumber: Int
        let id: TrackID
        let number: Int
        let title: String
    }

    private struct ImportAttachmentContext {
        let status: ImportProposalStatus
        let createdAlbumID: AlbumID?
        let rootID: StorageRootID?
        let expectedTrackCount: Int
        let rawCandidateCount: Int
        let albumTitle: String
        let candidates: [ImportedAttachmentCandidate]
        let existingDiscIDs: [Int: DiscID]
        let existingTracks: [CatalogueAttachmentTrack]
    }

    public init(url: URL) throws {
        var handle: OpaquePointer?
        let flags = SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX
        let result = sqlite3_open_v2(url.path, &handle, flags, nil)
        guard result == SQLITE_OK, let handle else {
            defer { if let handle { sqlite3_close(handle) } }
            throw DatabaseError.sqlite(message: "Unable to open SQLite database at \(url.path).")
        }
        connectionHandle = SQLiteHandle(handle)
        try Self.execute("PRAGMA foreign_keys = ON; PRAGMA journal_mode = WAL;", on: handle)
    }

    public func migrate() throws {
        try SchemaMigrator.migrate(connection)
        try rebuildCatalogueSearchIndex()
    }

    public func schemaVersion() throws -> Int {
        try Int(Self.scalarInt("PRAGMA user_version;", on: connection))
    }

    public func currentRevision() throws -> Int64 {
        try Self.scalarInt("SELECT catalogue_revision FROM catalogue_state WHERE singleton_id = 1;", on: connection)
    }

    public func recentCatalogueActivity(limit: Int = 30) throws -> [CatalogueActivity] {
        guard (1...100).contains(limit) else { throw DatabaseError.invalidOperation("Activity history limit must be between 1 and 100.") }
        // Field rows use the same millisecond timestamp as their revision marker.
        // Keeping the existing schema lets the read-only snapshot format remain
        // compatible while still giving the Mac audit surface useful revision context.
        let markerStatement = try Self.prepare("SELECT occurred_at, new_value FROM edit_event WHERE entity_type = 'catalogue' AND field_name = 'catalogue_revision';", on: connection)
        defer { sqlite3_finalize(markerStatement) }
        var revisionsByTimestamp: [Int64: Int64] = [:]
        while sqlite3_step(markerStatement) == SQLITE_ROW {
            guard let occurredAt = Self.int(at: 0, from: markerStatement), let rawRevision = Self.text(at: 1, from: markerStatement), let revision = Int64(rawRevision) else { continue }
            revisionsByTimestamp[occurredAt] = max(revisionsByTimestamp[occurredAt] ?? 0, revision)
        }

        let statement = try Self.prepare("SELECT id, entity_type, entity_id, field_name, old_value, new_value, source, occurred_at FROM edit_event ORDER BY occurred_at DESC, rowid DESC LIMIT ?;", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(Int64(limit), at: 1, to: statement)
        var activity: [CatalogueActivity] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let rawID = Self.text(at: 0, from: statement), let id = UUID(uuidString: rawID), let entityType = Self.text(at: 1, from: statement), let entityID = Self.text(at: 2, from: statement), let fieldName = Self.text(at: 3, from: statement), let occurredAt = Self.int(at: 7, from: statement) else { continue }
            let oldValue = Self.text(at: 4, from: statement)
            let newValue = Self.text(at: 5, from: statement)
            let isRevisionMarker = entityType == "catalogue" && fieldName == "catalogue_revision"
            let revisionValue = isRevisionMarker
                ? (newValue.flatMap(Int64.init) ?? 0)
                : (revisionsByTimestamp[occurredAt] ?? 0)
            activity.append(.init(id: id, revision: revisionValue, entityType: entityType, entityID: entityID, fieldName: fieldName, oldValue: oldValue, newValue: newValue, source: Self.text(at: 6, from: statement) ?? "", occurredAt: Self.date(fromMilliseconds: occurredAt)))
        }
        return activity
    }

    public func createConsistentBackup(at url: URL) throws {
        let source = try connection
        var destination: OpaquePointer?
        guard sqlite3_open_v2(url.path, &destination, SQLITE_OPEN_CREATE | SQLITE_OPEN_READWRITE | SQLITE_OPEN_FULLMUTEX, nil) == SQLITE_OK, let destination else {
            defer { if let destination { sqlite3_close(destination) } }
            throw DatabaseError.sqlite(message: "Unable to create backup database at \(url.path).")
        }
        defer { sqlite3_close(destination) }
        guard let backup = sqlite3_backup_init(destination, "main", source, "main") else {
            throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(destination)))
        }
        let stepResult = sqlite3_backup_step(backup, -1)
        let finishResult = sqlite3_backup_finish(backup)
        guard stepResult == SQLITE_DONE else {
            throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(destination)))
        }
        guard finishResult == SQLITE_OK else {
            throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(destination)))
        }
        try Self.execute("PRAGMA foreign_keys = ON;", on: destination)
        guard Self.textResult("PRAGMA integrity_check;", on: destination) == "ok" else {
            throw DatabaseError.sqlite(message: "Backup integrity check failed.")
        }
    }

    public static func verifyDatabaseFile(at url: URL) throws {
        try verifyDatabaseFile(at: url, immutable: false)
    }

    /// Only for self-contained backup payloads, never a live catalogue/WAL pair.
    public static func verifyStandaloneBackupFile(at url: URL) throws {
        try verifyDatabaseFile(at: url, immutable: true)
    }

    private static func verifyDatabaseFile(at url: URL, immutable: Bool) throws {
        try withReadOnlyDatabaseFile(at: url, immutable: immutable) { handle in
            try verifyDatabase(handle)
        }
    }

    /// Reads archive metadata from the self-contained SQLite copy without
    /// creating sidecars or touching the live catalogue.
    public static func standaloneBackupCatalogueMetadata(at url: URL) throws -> (revision: Int64, artworkPaths: [String]) {
        try withReadOnlyDatabaseFile(at: url, immutable: true) { handle in
            try verifyDatabase(handle)
            let revision = try scalarInt("SELECT catalogue_revision FROM catalogue_state WHERE singleton_id = 1;", on: handle)
            return (revision, try managedArtworkLocalPaths(on: handle))
        }
    }

    private static func withReadOnlyDatabaseFile<Value>(
        at url: URL, immutable: Bool, _ read: (OpaquePointer) throws -> Value
    ) throws -> Value {
        var handle: OpaquePointer?
        var components = URLComponents(url: url, resolvingAgainstBaseURL: true)
        components?.queryItems = [URLQueryItem(name: "immutable", value: "1")]
        let path: String
        if immutable {
            guard url.isFileURL, let uri = components?.url?.absoluteString else {
                throw DatabaseError.invalidOperation("Standalone backup verification requires a local file URL.")
            }
            path = uri
        } else {
            path = url.path
        }
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_FULLMUTEX | (immutable ? SQLITE_OPEN_URI : 0)
        let result = sqlite3_open_v2(path, &handle, flags, nil)
        guard result == SQLITE_OK, let handle else {
            defer { if let handle { sqlite3_close(handle) } }
            throw DatabaseError.sqlite(message: "Unable to open the catalogue archive database.")
        }
        defer { sqlite3_close(handle) }
        return try read(handle)
    }

    private static func verifyDatabase(_ handle: OpaquePointer) throws {
        let integrity = Self.textResult("PRAGMA integrity_check;", on: handle)
        guard integrity == "ok" else {
            throw DatabaseError.sqlite(message: "Catalogue archive database integrity check failed: \(integrity ?? String(cString: sqlite3_errmsg(handle)))")
        }
        let version = Int(try Self.scalarInt("PRAGMA user_version;", on: handle))
        guard (1...SchemaMigrator.currentVersion).contains(version) else {
            throw DatabaseError.invalidOperation("The catalogue archive uses unsupported database schema \(version).")
        }
    }

    public func catalogueCleanupPreview() throws -> CatalogueCleanupPreview {
        .init(
            supersededImportBatchCount: Int(try Self.scalarInt(Self.supersededImportBatchCountSQL, on: connection)),
            orphanContributorCount: Int(try Self.scalarInt(Self.orphanContributorCountSQL, on: connection)),
            unusedLocationCount: Int(try Self.scalarInt(Self.unusedLocationCountSQL, on: connection))
        )
    }

    public func performCatalogueCleanup(_ options: CatalogueCleanupOptions) throws -> CatalogueCleanupResult {
        var removedImportBatches = 0
        var removedContributors = 0
        var removedLocations = 0
        try transaction {
            if options.removeSupersededImportBatches {
                try Self.execute(Self.deleteSupersededImportBatchesSQL, on: connection)
                removedImportBatches = Int(sqlite3_changes(try connection))
            }
            if options.removeOrphanContributors {
                try Self.execute("DELETE FROM contributor WHERE NOT EXISTS (SELECT 1 FROM album_contributor WHERE album_contributor.contributor_id = contributor.id) AND NOT EXISTS (SELECT 1 FROM track_contributor WHERE track_contributor.contributor_id = contributor.id);", on: connection)
                removedContributors = Int(sqlite3_changes(try connection))
            }
            if options.removeUnusedLocations {
                while true {
                    try Self.execute(Self.deleteUnusedLeafLocationsSQL, on: connection)
                    let removed = Int(sqlite3_changes(try connection))
                    removedLocations += removed
                    if removed == 0 { break }
                }
            }
            if removedImportBatches + removedContributors + removedLocations > 0 {
                try incrementRevision()
            }
        }
        return .init(
            removedImportBatchCount: removedImportBatches,
            removedContributorCount: removedContributors,
            removedLocationCount: removedLocations
        )
    }

    public func resetCataloguePreservingStorageRoots(confirmation: String) throws {
        guard confirmation == "RESET" else {
            throw DatabaseError.invalidOperation("Type RESET exactly before clearing the catalogue.")
        }
        try transaction {
            try Self.execute("DELETE FROM import_batch;", on: connection)
            try Self.execute("DELETE FROM playlist;", on: connection)
            try Self.execute("DELETE FROM box_set_album;", on: connection)
            try Self.execute("DELETE FROM digital_asset;", on: connection)
            try Self.execute("DELETE FROM artwork;", on: connection)
            try Self.execute("DELETE FROM external_identifier;", on: connection)
            try Self.execute("DELETE FROM album;", on: connection)
            try Self.execute("DELETE FROM contributor;", on: connection)
            try Self.execute("DELETE FROM box_set;", on: connection)
            try Self.execute("UPDATE physical_location SET parent_id = NULL; DELETE FROM physical_location;", on: connection)
            try Self.execute("DELETE FROM edit_event; DELETE FROM catalogue_search;", on: connection)
            try incrementRevision()
        }
    }

    public func remapManagedArtworkPaths(_ mappings: [String: String]) throws {
        guard !mappings.isEmpty else { return }
        try transaction {
            let artwork = try Self.prepare("UPDATE artwork SET local_path = ? WHERE local_path = ?;", on: connection)
            defer { sqlite3_finalize(artwork) }
            let selection = try Self.prepare("UPDATE external_metadata_selection SET artwork_local_path = ? WHERE artwork_local_path = ?;", on: connection)
            defer { sqlite3_finalize(selection) }
            for (oldPath, newPath) in mappings {
                for statement in [artwork, selection] {
                    sqlite3_reset(statement)
                    sqlite3_clear_bindings(statement)
                    try Self.bind(newPath, at: 1, to: statement)
                    try Self.bind(oldPath, at: 2, to: statement)
                    try Self.stepDone(statement, connection: connection)
                }
            }
        }
    }

    public func managedArtworkLocalPaths() throws -> [String] {
        try Self.managedArtworkLocalPaths(on: connection)
    }

    private static func managedArtworkLocalPaths(on connection: OpaquePointer) throws -> [String] {
        let statement = try Self.prepare(
            "SELECT local_path FROM artwork WHERE local_path IS NOT NULL UNION SELECT artwork_local_path FROM external_metadata_selection WHERE artwork_local_path IS NOT NULL ORDER BY 1;",
            on: connection
        )
        defer { sqlite3_finalize(statement) }
        var paths: [String] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            if let path = Self.text(at: 0, from: statement), !path.isEmpty { paths.append(path) }
        }
        return paths
    }

    public func checkpointWAL() throws {
        let connection = try self.connection
        let result = sqlite3_wal_checkpoint_v2(connection, "main", SQLITE_CHECKPOINT_TRUNCATE, nil, nil)
        if result == SQLITE_BUSY || result == SQLITE_LOCKED {
            throw DatabaseError.invalidOperation("SQLite could not checkpoint the catalogue because it is in use. Close other catalogue connections and try again.")
        }
        guard result == SQLITE_OK else {
            throw DatabaseError.sqlite(message: "SQLite could not checkpoint the catalogue: \(String(cString: sqlite3_errmsg(connection)))")
        }
    }

    public func checkpointAndCloseForReplacement() throws {
        try checkpointWAL()
        try Task.checkCancellation()
        try close()
    }

    public func close() throws {
        try connectionHandle.close()
    }

    public func createStorageRoot(_ draft: NewStorageRoot) throws -> StorageRoot {
        let valid = try draft.validated()
        let id = StorageRootID(); let now = Date()
        try transaction {
            let statement = try Self.prepare("INSERT INTO storage_root (id, display_name, last_known_path, bookmark_data, volume_identifier, status, last_seen_at, bookmark_needs_refresh, scope) VALUES (?, ?, ?, ?, ?, ?, ?, 0, ?);", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(id.description, at: 1, to: statement); try Self.bind(valid.displayName, at: 2, to: statement); try Self.bind(valid.lastKnownPath, at: 3, to: statement); try Self.bind(valid.bookmarkData, at: 4, to: statement); try Self.bind(valid.volumeIdentifier, at: 5, to: statement); try Self.bind(valid.status.rawValue, at: 6, to: statement); try Self.bind(valid.status == .available ? Self.milliseconds(now) : nil, at: 7, to: statement); try Self.bind(valid.scope.rawValue, at: 8, to: statement); try Self.stepDone(statement, connection: connection)
            try incrementRevision()
        }
        return .init(id: id, displayName: valid.displayName, lastKnownPath: valid.lastKnownPath, bookmarkData: valid.bookmarkData, volumeIdentifier: valid.volumeIdentifier, status: valid.status, scope: valid.scope, bookmarkNeedsRefresh: false, lastSeenAt: valid.status == .available ? now : nil)
    }

    public func storageRoots() throws -> [StorageRoot] {
        let statement = try Self.prepare("SELECT id, display_name, last_known_path, bookmark_data, volume_identifier, status, scope, bookmark_needs_refresh, last_seen_at FROM storage_root ORDER BY display_name COLLATE NOCASE;", on: connection)
        defer { sqlite3_finalize(statement) }
        var values: [StorageRoot] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let rawID = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: rawID), let rawStatus = Self.text(at: 5, from: statement), let status = StorageRootStatus(rawValue: rawStatus), let rawScope = Self.text(at: 6, from: statement), let scope = StorageRootScope(rawValue: rawScope) else { throw DatabaseError.invalidIdentifier("storage_root") }
            values.append(.init(id: .init(rawValue: uuid), displayName: Self.text(at: 1, from: statement) ?? "", lastKnownPath: Self.text(at: 2, from: statement) ?? "", bookmarkData: Self.data(at: 3, from: statement), volumeIdentifier: Self.text(at: 4, from: statement), status: status, scope: scope, bookmarkNeedsRefresh: Self.int(at: 7, from: statement) == 1, lastSeenAt: Self.int(at: 8, from: statement).map(Self.date(fromMilliseconds:))))
        }
        return values
    }

    public func albumIDs(withAssetsIn scope: StorageRootScope) throws -> Set<AlbumID> {
        let statement = try Self.prepare("SELECT DISTINCT disc.album_id FROM digital_asset JOIN storage_root ON storage_root.id = digital_asset.storage_root_id JOIN track ON track.id = digital_asset.track_id JOIN disc ON disc.id = track.disc_id JOIN album ON album.id = disc.album_id WHERE album.deleted_at IS NULL AND storage_root.scope = ?;", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(scope.rawValue, at: 1, to: statement)
        var values = Set<AlbumID>()
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let rawID = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: rawID) else { throw DatabaseError.invalidIdentifier("album scope") }
            values.insert(.init(rawValue: uuid))
        }
        return values
    }

    public func renameStorageRoot(_ id: StorageRootID, to displayName: String) throws {
        guard !displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ValidationError.requiredField("Storage root name") }
        try transaction {
            let statement = try Self.prepare("UPDATE storage_root SET display_name = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(displayName, at: 1, to: statement); try Self.bind(id.description, at: 2, to: statement); try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Storage root") }; try incrementRevision()
        }
    }

    public func updateStorageRootScope(_ id: StorageRootID, to scope: StorageRootScope) throws {
        try transaction {
            let statement = try Self.prepare("UPDATE storage_root SET scope = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(scope.rawValue, at: 1, to: statement); try Self.bind(id.description, at: 2, to: statement); try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Storage root") }
            try incrementRevision()
        }
    }

    public func updateStorageRootAccess(_ id: StorageRootID, status: StorageRootStatus, lastKnownPath: String? = nil, bookmarkData: Data? = nil, bookmarkNeedsRefresh: Bool = false) throws {
        try transaction {
            let statement = try Self.prepare("UPDATE storage_root SET status = ?, last_known_path = COALESCE(?, last_known_path), bookmark_data = COALESCE(?, bookmark_data), bookmark_needs_refresh = ?, last_seen_at = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(status.rawValue, at: 1, to: statement); try Self.bind(lastKnownPath, at: 2, to: statement); try Self.bind(bookmarkData, at: 3, to: statement); try Self.bind(bookmarkNeedsRefresh ? 1 : 0, at: 4, to: statement); try Self.bind(status == .available ? Self.milliseconds(Date()) : nil, at: 5, to: statement); try Self.bind(id.description, at: 6, to: statement); try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Storage root") }; try incrementRevision()
        }
    }

    public func renewStorageRootBookmark(_ id: StorageRootID, expectedPath: String, bookmarkData: Data) throws {
        guard !bookmarkData.isEmpty else { throw DatabaseError.invalidOperation("Folder permission bookmark is empty.") }
        try transaction {
            let statement = try Self.prepare("UPDATE storage_root SET bookmark_data = ?, status = 'available', bookmark_needs_refresh = 0, last_seen_at = ? WHERE id = ? AND last_known_path = ?;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(bookmarkData, at: 1, to: statement)
            try Self.bind(Self.milliseconds(Date()), at: 2, to: statement)
            try Self.bind(id.description, at: 3, to: statement)
            try Self.bind(expectedPath, at: 4, to: statement)
            try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.invalidOperation("The registered folder changed or was removed. Reopen Music Folders and try again.") }
            try incrementRevision()
        }
    }

    /// A coherent read snapshot; does not refresh roots, migrate, or change revision.
    public func folderRecoveryManifest(rootID: StorageRootID) throws -> FolderRecoveryManifest {
        try Self.execute("BEGIN DEFERRED;", on: connection)
        do {
            let rootStatement = try Self.prepare("SELECT display_name, last_known_path, volume_identifier, scope, status, bookmark_data FROM storage_root WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(rootStatement) }
            try Self.bind(rootID.description, at: 1, to: rootStatement)
            let rootResult = sqlite3_step(rootStatement)
            guard rootResult == SQLITE_ROW else {
                if rootResult == SQLITE_DONE { throw DatabaseError.notFound("Storage root") }
                throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection)))
            }
            guard let name = Self.text(at: 0, from: rootStatement), let path = Self.text(at: 1, from: rootStatement),
                  let scopeValue = Self.text(at: 3, from: rootStatement), let scope = StorageRootScope(rawValue: scopeValue),
                  let statusValue = Self.text(at: 4, from: rootStatement), let status = StorageRootStatus(rawValue: statusValue) else {
                throw DatabaseError.invalidOperation("Registered folder metadata is invalid.")
            }
            let digest = Self.data(at: 5, from: rootStatement).map { SHA256.hash(data: $0).map { String(format: "%02x", $0) }.joined() }
            let root = FolderRecoveryRootSnapshot(id: rootID, displayName: name, registeredPath: path,
                volumeIdentifier: Self.text(at: 2, from: rootStatement), scope: scope, status: status, bookmarkDigest: digest)
            let revision = try currentRevision()
            let statement = try Self.prepare("SELECT id, track_id, relative_path, content_hash, cue_start_ms, cue_end_ms FROM digital_asset WHERE storage_root_id = ? ORDER BY relative_path COLLATE BINARY, id;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(rootID.description, at: 1, to: statement)
            var references: [FolderRecoveryReference] = []
            var result = sqlite3_step(statement)
            while result == SQLITE_ROW {
                guard let asset = Self.text(at: 0, from: statement).flatMap(UUID.init(uuidString:)),
                      let track = Self.text(at: 1, from: statement).flatMap(UUID.init(uuidString:)),
                      let relativePath = Self.text(at: 2, from: statement) else { throw DatabaseError.invalidIdentifier("Recovery reference") }
                references.append(.init(assetID: .init(rawValue: asset), trackID: .init(rawValue: track), relativePath: relativePath,
                    expectedContentHash: Self.text(at: 3, from: statement), cueStartMilliseconds: Self.int(at: 4, from: statement), cueEndMilliseconds: Self.int(at: 5, from: statement)))
                result = sqlite3_step(statement)
            }
            guard result == SQLITE_DONE else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
            try Self.execute("COMMIT;", on: connection)
            return .init(root: root, catalogueRevision: revision, references: references)
        } catch {
            try? Self.execute("ROLLBACK;", on: connection)
            throw error
        }
    }

    public func deleteStorageRoot(_ id: StorageRootID) throws {
        try transaction {
            guard !(try Self.exists("SELECT 1 FROM digital_asset WHERE storage_root_id = ? LIMIT 1;", value: id.description, on: connection)) else { throw DatabaseError.invalidOperation("A storage root with digital assets cannot be removed.") }
            let statement = try Self.prepare("DELETE FROM storage_root WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(id.description, at: 1, to: statement); try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Storage root") }; try incrementRevision()
        }
    }

    public func createImportBatch(storageRootID: StorageRootID, sourceDescription: String) throws -> ImportBatch {
        let id = ImportBatchID(); let now = Date()
        try transaction {
            let root = try Self.prepare("SELECT status FROM storage_root WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(root) }; try Self.bind(storageRootID.description, at: 1, to: root)
            guard sqlite3_step(root) == SQLITE_ROW else { throw DatabaseError.notFound("Storage root") }
            guard Self.text(at: 0, from: root) == StorageRootStatus.available.rawValue else { throw DatabaseError.invalidOperation("The selected storage root is not available.") }
            let statement = try Self.prepare("INSERT INTO import_batch (id, kind, status, source_description, started_at, storage_root_id) VALUES (?, 'scan', ?, ?, ?, ?);", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(id.description, at: 1, to: statement); try Self.bind(ImportBatchStatus.scanning.rawValue, at: 2, to: statement); try Self.bind(sourceDescription, at: 3, to: statement); try Self.bind(Self.milliseconds(now), at: 4, to: statement); try Self.bind(storageRootID.description, at: 5, to: statement); try Self.stepDone(statement, connection: connection)
        }
        return .init(id: id, storageRootID: storageRootID, status: .scanning, sourceDescription: sourceDescription, startedAt: now, completedAt: nil, processedCount: 0, candidateCount: 0, errorCount: 0, errorSummary: nil)
    }

    public func importBatches() throws -> [ImportBatch] {
        let statement = try Self.prepare("SELECT id, storage_root_id, status, source_description, started_at, completed_at, processed_count, candidate_count, error_count, error_summary FROM import_batch WHERE kind = 'scan' ORDER BY started_at DESC;", on: connection)
        defer { sqlite3_finalize(statement) }; var values: [ImportBatch] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let rawID = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: rawID), let rawStatus = Self.text(at: 2, from: statement), let status = ImportBatchStatus(rawValue: rawStatus) else { throw DatabaseError.invalidIdentifier("import_batch") }
            let rootID = Self.text(at: 1, from: statement).flatMap(UUID.init(uuidString:)).map(StorageRootID.init(rawValue:))
            values.append(.init(id: .init(rawValue: uuid), storageRootID: rootID, status: status, sourceDescription: Self.text(at: 3, from: statement), startedAt: Self.date(fromMilliseconds: Self.int(at: 4, from: statement) ?? 0), completedAt: Self.int(at: 5, from: statement).map(Self.date(fromMilliseconds:)), processedCount: Int(Self.int(at: 6, from: statement) ?? 0), candidateCount: Int(Self.int(at: 7, from: statement) ?? 0), errorCount: Int(Self.int(at: 8, from: statement) ?? 0), errorSummary: Self.text(at: 9, from: statement)))
        }
        return values
    }

    public func importCandidates(batchID: ImportBatchID) throws -> [ImportCandidate] {
        let statement = try Self.prepare("SELECT id, status, proposed_payload, error_message, metadata_payload, proposal_id FROM import_candidate WHERE batch_id = ? ORDER BY rowid;", on: connection)
        defer { sqlite3_finalize(statement) }; try Self.bind(batchID.description, at: 1, to: statement); var values: [ImportCandidate] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let rawID = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: rawID), let rawStatus = Self.text(at: 1, from: statement), let status = ImportCandidateStatus(rawValue: rawStatus) else { throw DatabaseError.invalidIdentifier("import_candidate") }
            let payload = Self.data(at: 2, from: statement).flatMap { try? JSONDecoder().decode(ImportCandidatePayload.self, from: $0) }
            let metadata = Self.data(at: 4, from: statement).flatMap { try? JSONDecoder().decode(EmbeddedMetadataPayload.self, from: $0) }
            values.append(.init(id: .init(rawValue: uuid), batchID: batchID, status: status, payload: payload, errorMessage: Self.text(at: 3, from: statement), metadata: metadata, proposalID: Self.text(at: 5, from: statement).flatMap(UUID.init(uuidString:))))
        }
        return values
    }

    /// Returns only files from this batch that are not already represented by a
    /// root-relative digital-asset path. This is display guidance for rescans;
    /// it does not infer an album, alter candidates, or create catalogue data.
    public func unregisteredImportCandidates(batchID: ImportBatchID) throws -> [ImportCandidate] {
        let batch = try Self.prepare("SELECT storage_root_id FROM import_batch WHERE id = ?;", on: connection)
        defer { sqlite3_finalize(batch) }
        try Self.bind(batchID.description, at: 1, to: batch)
        guard sqlite3_step(batch) == SQLITE_ROW else { throw DatabaseError.notFound("Import batch") }
        guard let rootID = Self.text(at: 0, from: batch) else { return try importCandidates(batchID: batchID) }

        let assets = try Self.prepare("SELECT relative_path FROM digital_asset WHERE storage_root_id = ?;", on: connection)
        defer { sqlite3_finalize(assets) }
        try Self.bind(rootID, at: 1, to: assets)
        var registeredPaths = Set<String>()
        while sqlite3_step(assets) == SQLITE_ROW {
            if let path = Self.text(at: 0, from: assets) { registeredPaths.insert(path) }
        }
        return try importCandidates(batchID: batchID).filter { candidate in
            guard let payload = candidate.payload else { return false }
            return !registeredPaths.contains(payload.relativePath)
        }
    }

    public func reconcileCompletedScan(batchID: ImportBatchID, rootID: StorageRootID, discoveredRelativePaths: [String]) throws {
        try transaction {
            let batch = try Self.prepare("SELECT storage_root_id, status FROM import_batch WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(batch) }
            try Self.bind(batchID.description, at: 1, to: batch)
            guard sqlite3_step(batch) == SQLITE_ROW, Self.text(at: 0, from: batch) == rootID.description else { throw DatabaseError.notFound("Import batch") }
            guard Self.text(at: 1, from: batch) == ImportBatchStatus.completed.rawValue else { throw DatabaseError.invalidOperation("Only a completed scan can be reconciled.") }
            let root = try Self.prepare("SELECT status FROM storage_root WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(root) }
            try Self.bind(rootID.description, at: 1, to: root)
            guard sqlite3_step(root) == SQLITE_ROW, Self.text(at: 0, from: root) == StorageRootStatus.available.rawValue else { throw DatabaseError.invalidOperation("An unavailable music folder cannot be used to report missing files.") }
            let clear = try Self.prepare("DELETE FROM root_scan_missing_asset WHERE batch_id = ?;", on: connection)
            defer { sqlite3_finalize(clear) }
            try Self.bind(batchID.description, at: 1, to: clear); try Self.stepDone(clear, connection: connection)
            let known = try Self.prepare("SELECT id, relative_path FROM digital_asset WHERE storage_root_id = ?;", on: connection)
            defer { sqlite3_finalize(known) }
            try Self.bind(rootID.description, at: 1, to: known)
            let discovered = Set(discoveredRelativePaths)
            let insert = try Self.prepare("INSERT OR IGNORE INTO root_scan_missing_asset (batch_id, asset_id) VALUES (?, ?);", on: connection)
            defer { sqlite3_finalize(insert) }
            while sqlite3_step(known) == SQLITE_ROW {
                guard let rawAssetID = Self.text(at: 0, from: known), let path = Self.text(at: 1, from: known) else { continue }
                guard !discovered.contains(path) else { continue }
                sqlite3_reset(insert); sqlite3_clear_bindings(insert)
                try Self.bind(batchID.description, at: 1, to: insert); try Self.bind(rawAssetID, at: 2, to: insert); try Self.stepDone(insert, connection: connection)
            }
        }
    }

    public func missingAssetReviews(batchID: ImportBatchID) throws -> [MissingAssetReview] {
        let statement = try Self.prepare("SELECT digital_asset.id, album.id, album.title, track.title, digital_asset.relative_path FROM root_scan_missing_asset JOIN digital_asset ON digital_asset.id = root_scan_missing_asset.asset_id JOIN track ON track.id = digital_asset.track_id JOIN disc ON disc.id = track.disc_id JOIN album ON album.id = disc.album_id WHERE root_scan_missing_asset.batch_id = ? ORDER BY album.title COLLATE NOCASE, disc.number, track.number;", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(batchID.description, at: 1, to: statement)
        var values: [MissingAssetReview] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let rawAssetID = Self.text(at: 0, from: statement), let assetID = UUID(uuidString: rawAssetID), let rawAlbumID = Self.text(at: 1, from: statement), let albumID = UUID(uuidString: rawAlbumID) else { throw DatabaseError.invalidIdentifier("Missing asset review") }
            values.append(.init(id: .init(rawValue: assetID), albumID: .init(rawValue: albumID), albumTitle: Self.text(at: 2, from: statement) ?? "", trackTitle: Self.text(at: 3, from: statement) ?? "", relativePath: Self.text(at: 4, from: statement) ?? ""))
        }
        return values
    }

    public func confirmAssetMissing(_ assetID: DigitalAssetID, in batchID: ImportBatchID) throws {
        try transaction {
            let review = try Self.prepare("SELECT 1 FROM root_scan_missing_asset WHERE batch_id = ? AND asset_id = ?;", on: connection)
            defer { sqlite3_finalize(review) }
            try Self.bind(batchID.description, at: 1, to: review); try Self.bind(assetID.description, at: 2, to: review)
            guard sqlite3_step(review) == SQLITE_ROW else { throw DatabaseError.notFound("Missing asset review") }
            let update = try Self.prepare("UPDATE digital_asset SET availability = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(update) }
            try Self.bind(DigitalAssetAvailability.missing.rawValue, at: 1, to: update); try Self.bind(assetID.description, at: 2, to: update); try Self.stepDone(update, connection: connection)
            let delete = try Self.prepare("DELETE FROM root_scan_missing_asset WHERE batch_id = ? AND asset_id = ?;", on: connection)
            defer { sqlite3_finalize(delete) }
            try Self.bind(batchID.description, at: 1, to: delete); try Self.bind(assetID.description, at: 2, to: delete); try Self.stepDone(delete, connection: connection)
            try incrementRevision()
        }
    }

    public func removeMissingAssetReference(_ assetID: DigitalAssetID, in batchID: ImportBatchID) throws {
        try transaction {
            let review = try Self.prepare("SELECT 1 FROM root_scan_missing_asset WHERE batch_id = ? AND asset_id = ?;", on: connection)
            defer { sqlite3_finalize(review) }
            try Self.bind(batchID.description, at: 1, to: review); try Self.bind(assetID.description, at: 2, to: review)
            guard sqlite3_step(review) == SQLITE_ROW else { throw DatabaseError.notFound("Missing asset review") }

            let delete = try Self.prepare("DELETE FROM digital_asset WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(delete) }
            try Self.bind(assetID.description, at: 1, to: delete); try Self.stepDone(delete, connection: connection)
            try incrementRevision()
        }
    }

    public func recordImportCandidate(batchID: ImportBatchID, payload: ImportCandidatePayload) throws {
        let data = try JSONEncoder().encode(payload); let id = ImportCandidateID()
        try transaction {
            let statement = try Self.prepare("INSERT INTO import_candidate (id, batch_id, status, proposed_payload) VALUES (?, ?, ?, ?);", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(id.description, at: 1, to: statement); try Self.bind(batchID.description, at: 2, to: statement); try Self.bind(ImportCandidateStatus.pending.rawValue, at: 3, to: statement); try Self.bind(data, at: 4, to: statement); try Self.stepDone(statement, connection: connection)
            try incrementImportProgress(batchID: batchID, candidates: 1, errors: 0)
        }
    }

    public func recordImportError(batchID: ImportBatchID, message: String) throws {
        let id = ImportCandidateID()
        try transaction {
            let statement = try Self.prepare("INSERT INTO import_candidate (id, batch_id, status, proposed_payload, error_message) VALUES (?, ?, ?, ?, ?);", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(id.description, at: 1, to: statement); try Self.bind(batchID.description, at: 2, to: statement); try Self.bind(ImportCandidateStatus.failed.rawValue, at: 3, to: statement); try Self.bind(Data(), at: 4, to: statement); try Self.bind(message, at: 5, to: statement); try Self.stepDone(statement, connection: connection)
            try incrementImportProgress(batchID: batchID, candidates: 0, errors: 1)
        }
    }

    public func saveEmbeddedMetadata(_ metadata: EmbeddedMetadataPayload, for candidateID: ImportCandidateID) throws {
        let data = try JSONEncoder().encode(metadata)
        try transaction {
            let statement = try Self.prepare("UPDATE import_candidate SET status = 'proposed', metadata_payload = ?, error_message = NULL WHERE id = ? AND status IN ('pending', 'proposed');", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(data, at: 1, to: statement); try Self.bind(candidateID.description, at: 2, to: statement); try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Import candidate") }
        }
    }

    public func importReleaseProposals(batchID: ImportBatchID) throws -> [ImportReleaseProposal] {
        let statement = try Self.prepare("SELECT id, title, artist, disc_count, track_count, confidence, provenance, status, created_album_id, country_code, catalogue_number FROM import_release_proposal WHERE batch_id = ? ORDER BY title COLLATE NOCASE;", on: connection)
        defer { sqlite3_finalize(statement) }; try Self.bind(batchID.description, at: 1, to: statement); var values: [ImportReleaseProposal] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let rawID = Self.text(at: 0, from: statement), let id = UUID(uuidString: rawID), let rawStatus = Self.text(at: 7, from: statement), let status = ImportProposalStatus(rawValue: rawStatus) else { throw DatabaseError.invalidIdentifier("import_release_proposal") }
            values.append(.init(id: id, batchID: batchID, title: Self.text(at: 1, from: statement) ?? "", artist: Self.text(at: 2, from: statement), discCount: Int(Self.int(at: 3, from: statement) ?? 1), trackCount: Int(Self.int(at: 4, from: statement) ?? 0), confidence: sqlite3_column_double(statement, 5), provenance: Self.text(at: 6, from: statement) ?? "", status: status, createdAlbumID: Self.text(at: 8, from: statement).flatMap(UUID.init(uuidString:)).map(AlbumID.init(rawValue:)), countryCode: Self.text(at: 9, from: statement), catalogueNumber: Self.text(at: 10, from: statement)))
        }
        return values
    }

    public func rebuildImportReleaseProposals(batchID: ImportBatchID, drafts: [ImportReleaseProposalDraft]) throws {
        try transaction {
            let clear = try Self.prepare("UPDATE import_candidate SET proposal_id = NULL WHERE batch_id = ?;", on: connection)
            defer { sqlite3_finalize(clear) }; try Self.bind(batchID.description, at: 1, to: clear); try Self.stepDone(clear, connection: connection)
            let delete = try Self.prepare("DELETE FROM import_release_proposal WHERE batch_id = ?;", on: connection)
            defer { sqlite3_finalize(delete) }; try Self.bind(batchID.description, at: 1, to: delete); try Self.stepDone(delete, connection: connection)
            let now = Self.milliseconds(Date())
            for draft in drafts {
                let proposalID = UUID()
                let insert = try Self.prepare("INSERT INTO import_release_proposal (id, batch_id, title, artist, disc_count, track_count, confidence, provenance, status, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'proposed', ?, ?);", on: connection)
                defer { sqlite3_finalize(insert) }; try Self.bind(proposalID.uuidString.lowercased(), at: 1, to: insert); try Self.bind(batchID.description, at: 2, to: insert); try Self.bind(draft.title, at: 3, to: insert); try Self.bind(draft.artist, at: 4, to: insert); try Self.bind(Int64(draft.discCount), at: 5, to: insert); try Self.bind(Int64(draft.candidateIDs.count), at: 6, to: insert); try Self.bind(draft.confidence, at: 7, to: insert); try Self.bind(draft.provenance, at: 8, to: insert); try Self.bind(now, at: 9, to: insert); try Self.bind(now, at: 10, to: insert); try Self.stepDone(insert, connection: connection)
                for candidateID in draft.candidateIDs {
                    let attach = try Self.prepare("UPDATE import_candidate SET proposal_id = ? WHERE id = ? AND batch_id = ?;", on: connection)
                    defer { sqlite3_finalize(attach) }; try Self.bind(proposalID.uuidString.lowercased(), at: 1, to: attach); try Self.bind(candidateID.description, at: 2, to: attach); try Self.bind(batchID.description, at: 3, to: attach); try Self.stepDone(attach, connection: connection)
                }
            }
        }
    }

    public func updateImportReleaseProposal(_ id: UUID, status: ImportProposalStatus) throws {
        try transaction {
            let statement = try Self.prepare("UPDATE import_release_proposal SET status = ?, updated_at = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(status.rawValue, at: 1, to: statement); try Self.bind(Self.milliseconds(Date()), at: 2, to: statement); try Self.bind(id.uuidString.lowercased(), at: 3, to: statement); try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Import release proposal") }
        }
    }

    public func saveExternalMetadataSelection(importProposalID: UUID, provider: String, externalID: String, title: String, artist: String?, discCount: Int, countryCode: String? = nil, catalogueNumber: String? = nil, releaseDate: String? = nil, trackTitles: [String] = []) throws {
        let now = Self.milliseconds(Date())
        try transaction {
            guard try Self.exists("SELECT 1 FROM import_release_proposal WHERE id = ?;", value: importProposalID.uuidString.lowercased(), on: connection) else { throw DatabaseError.notFound("Import release proposal") }
            let statement = try Self.prepare("INSERT INTO external_metadata_selection (id, import_proposal_id, provider, external_id, title, artist, disc_count, country_code, catalogue_number, release_date, track_titles_payload, artwork_local_path, created_at, updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, NULL, ?, ?) ON CONFLICT(import_proposal_id) DO UPDATE SET provider = excluded.provider, external_id = excluded.external_id, title = excluded.title, artist = excluded.artist, disc_count = excluded.disc_count, country_code = excluded.country_code, catalogue_number = excluded.catalogue_number, release_date = excluded.release_date, track_titles_payload = excluded.track_titles_payload, artwork_local_path = NULL, updated_at = excluded.updated_at;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(UUID().uuidString.lowercased(), at: 1, to: statement); try Self.bind(importProposalID.uuidString.lowercased(), at: 2, to: statement); try Self.bind(provider, at: 3, to: statement); try Self.bind(externalID, at: 4, to: statement); try Self.bind(title, at: 5, to: statement); try Self.bind(artist, at: 6, to: statement); try Self.bind(Int64(max(1, discCount)), at: 7, to: statement); try Self.bind(countryCode, at: 8, to: statement); try Self.bind(catalogueNumber, at: 9, to: statement); try Self.bind(releaseDate, at: 10, to: statement); try Self.bind(try JSONEncoder().encode(trackTitles), at: 11, to: statement); try Self.bind(now, at: 12, to: statement); try Self.bind(now, at: 13, to: statement); try Self.stepDone(statement, connection: connection)
        }
    }

    public func externalMetadataSelection(importProposalID: UUID) throws -> ExternalMetadataSelection? {
        let statement = try Self.prepare("SELECT id, provider, external_id, title, artist, disc_count, country_code, catalogue_number, release_date, track_titles_payload, artwork_local_path FROM external_metadata_selection WHERE import_proposal_id = ?;", on: connection)
        defer { sqlite3_finalize(statement) }; try Self.bind(importProposalID.uuidString.lowercased(), at: 1, to: statement)
        guard sqlite3_step(statement) == SQLITE_ROW, let rawID = Self.text(at: 0, from: statement), let id = UUID(uuidString: rawID) else { return nil }
        let trackTitles = Self.data(at: 9, from: statement).flatMap { try? JSONDecoder().decode([String].self, from: $0) } ?? []
        return .init(id: id, importProposalID: importProposalID, provider: Self.text(at: 1, from: statement) ?? "", externalID: Self.text(at: 2, from: statement) ?? "", title: Self.text(at: 3, from: statement) ?? "", artist: Self.text(at: 4, from: statement), discCount: Int(Self.int(at: 5, from: statement) ?? 1), countryCode: Self.text(at: 6, from: statement), catalogueNumber: Self.text(at: 7, from: statement), releaseDate: Self.text(at: 8, from: statement), trackTitles: trackTitles, artworkLocalPath: Self.text(at: 10, from: statement))
    }

    public func setExternalMetadataArtworkPath(_ path: String, for selectionID: UUID) throws {
        try transaction {
            let statement = try Self.prepare("UPDATE external_metadata_selection SET artwork_local_path = ?, updated_at = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(path, at: 1, to: statement); try Self.bind(Self.milliseconds(Date()), at: 2, to: statement); try Self.bind(selectionID.uuidString.lowercased(), at: 3, to: statement); try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("External metadata selection") }
        }
    }

    public func createdAlbumID(forImportProposal proposalID: UUID) throws -> AlbumID? {
        let statement = try Self.prepare("SELECT created_album_id FROM import_release_proposal WHERE id = ?;", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(proposalID.uuidString.lowercased(), at: 1, to: statement)
        guard sqlite3_step(statement) == SQLITE_ROW else { throw DatabaseError.notFound("Import release proposal") }
        guard let rawID = Self.text(at: 0, from: statement), let id = UUID(uuidString: rawID) else { return nil }
        return .init(rawValue: id)
    }

    public func applyExternalMetadataSelection(_ selection: ExternalMetadataSelection, fields: ExternalMetadataFieldSelection) throws {
        try transaction {
            let existing = try Self.prepare("SELECT title, artist, disc_count, country_code, catalogue_number FROM import_release_proposal WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(existing) }; try Self.bind(selection.importProposalID.uuidString.lowercased(), at: 1, to: existing)
            guard sqlite3_step(existing) == SQLITE_ROW else { throw DatabaseError.notFound("Import release proposal") }
            let title = fields.title ? selection.title : (Self.text(at: 0, from: existing) ?? "")
            let artist = fields.artist ? selection.artist : Self.text(at: 1, from: existing)
            let discs = fields.discCount ? selection.discCount : Int(Self.int(at: 2, from: existing) ?? 1)
            let country = fields.countryCode ? selection.countryCode : Self.text(at: 3, from: existing)
            let catalogue = fields.catalogueNumber ? selection.catalogueNumber : Self.text(at: 4, from: existing)
            let update = try Self.prepare("UPDATE import_release_proposal SET title = ?, artist = ?, disc_count = ?, country_code = ?, catalogue_number = ?, provenance = provenance || ', ' || ?, updated_at = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(update) }; try Self.bind(title, at: 1, to: update); try Self.bind(artist, at: 2, to: update); try Self.bind(Int64(discs), at: 3, to: update); try Self.bind(country, at: 4, to: update); try Self.bind(catalogue, at: 5, to: update); try Self.bind(selection.provider, at: 6, to: update); try Self.bind(Self.milliseconds(Date()), at: 7, to: update); try Self.bind(selection.importProposalID.uuidString.lowercased(), at: 8, to: update); try Self.stepDone(update, connection: connection)
            guard fields.releaseDate || fields.trackTitles else { return }
            let candidates = try Self.prepare("SELECT id, metadata_payload FROM import_candidate WHERE proposal_id = ? ORDER BY rowid;", on: connection)
            defer { sqlite3_finalize(candidates) }
            try Self.bind(selection.importProposalID.uuidString.lowercased(), at: 1, to: candidates)
            var rows: [(id: String, metadata: EmbeddedMetadataPayload)] = []
            while sqlite3_step(candidates) == SQLITE_ROW {
                guard let id = Self.text(at: 0, from: candidates), let data = Self.data(at: 1, from: candidates), let metadata = try? JSONDecoder().decode(EmbeddedMetadataPayload.self, from: data) else { continue }
                rows.append((id, metadata))
            }
            rows.sort {
                let leftDisc = $0.metadata.discNumber ?? 1; let rightDisc = $1.metadata.discNumber ?? 1
                if leftDisc != rightDisc { return leftDisc < rightDisc }
                let leftTrack = $0.metadata.trackNumber ?? Int.max; let rightTrack = $1.metadata.trackNumber ?? Int.max
                return leftTrack == rightTrack ? $0.id < $1.id : leftTrack < rightTrack
            }
            if fields.trackTitles, rows.count != selection.trackTitles.count {
                throw DatabaseError.invalidOperation("Track titles were not applied because the imported and MusicBrainz track counts differ.")
            }
            let releaseYear = fields.releaseDate ? Int(selection.releaseDate?.prefix(4) ?? "") : nil
            let replace = try Self.prepare("UPDATE import_candidate SET metadata_payload = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(replace) }
            for (index, row) in rows.enumerated() {
                let metadata = EmbeddedMetadataPayload(title: fields.trackTitles ? selection.trackTitles[index] : row.metadata.title, albumTitle: row.metadata.albumTitle, artist: row.metadata.artist, albumArtist: row.metadata.albumArtist, discNumber: row.metadata.discNumber, trackNumber: row.metadata.trackNumber, durationMilliseconds: row.metadata.durationMilliseconds, rawTags: row.metadata.rawTags, provenance: row.metadata.provenance, releaseYear: releaseYear ?? row.metadata.releaseYear, genre: row.metadata.genre, codec: row.metadata.codec, sampleRateHz: row.metadata.sampleRateHz, bitDepth: row.metadata.bitDepth, channelCount: row.metadata.channelCount)
                sqlite3_reset(replace); sqlite3_clear_bindings(replace)
                try Self.bind(try JSONEncoder().encode(metadata), at: 1, to: replace); try Self.bind(row.id, at: 2, to: replace); try Self.stepDone(replace, connection: connection)
            }
        }
    }

    public func importAttachmentPreview(proposalID: UUID, albumID: AlbumID) throws -> ImportAttachmentPreview {
        let context = try Self.importAttachmentContext(proposalID: proposalID, albumID: albumID, on: connection)
        return try Self.importAttachmentPreview(proposalID: proposalID, albumID: albumID, context: context, on: connection)
    }

    /// Attaches a proposed or legacy-approved import proposal to an album that already
    /// represents the same edition. Catalogue metadata is deliberately left untouched. An empty
    /// target receives the imported disc/track structure; a populated target must
    /// match the proposal's disc and track counts exactly.
    public func attachImportReleaseProposal(_ proposalID: UUID, to albumID: AlbumID) throws -> AlbumID {
        var result: AlbumID?
        try transaction {
            let context = try Self.importAttachmentContext(proposalID: proposalID, albumID: albumID, on: connection)
            if let createdAlbumID = context.createdAlbumID {
                guard createdAlbumID == albumID else {
                    throw DatabaseError.invalidOperation("This proposal has already been added to another catalogue album.")
                }
                result = albumID
                return
            }
            guard context.status == .proposed || context.status == .approved else {
                throw DatabaseError.invalidOperation("Only a proposed or approved release can attach digital files.")
            }
            let preview = try Self.importAttachmentPreview(proposalID: proposalID, albumID: albumID, context: context, on: connection)
            guard preview.isCompatible else { throw DatabaseError.invalidOperation(preview.compatibilityMessage) }
            guard let rootID = context.rootID else { throw DatabaseError.notFound("Storage root") }
            let availability = try Self.importedAssetAvailability(rootID: rootID, on: connection)
            let candidatesByID = Dictionary(uniqueKeysWithValues: context.candidates.map { ($0.id, $0) })

            switch preview.mode {
            case .populateEmptyAlbum:
                var discIDs = context.existingDiscIDs
                for candidate in context.candidates {
                    let discID: DiscID
                    if let existing = discIDs[candidate.discNumber] {
                        discID = existing
                    } else {
                        discID = DiscID()
                        discIDs[candidate.discNumber] = discID
                        let insertDisc = try Self.prepare("INSERT INTO disc (id, album_id, number) VALUES (?, ?, ?);", on: connection)
                        defer { sqlite3_finalize(insertDisc) }
                        try Self.bind(discID.description, at: 1, to: insertDisc)
                        try Self.bind(albumID.description, at: 2, to: insertDisc)
                        try Self.bind(Int64(candidate.discNumber), at: 3, to: insertDisc)
                        try Self.stepDone(insertDisc, connection: connection)
                    }
                    let trackID = TrackID()
                    let trackNumber = try Self.importedTrackNumber(preferredNumber: candidate.preferredTrackNumber, discID: discID, on: connection)
                    let insertTrack = try Self.prepare("INSERT INTO track (id, disc_id, number, title, duration_ms) VALUES (?, ?, ?, ?, ?);", on: connection)
                    defer { sqlite3_finalize(insertTrack) }
                    try Self.bind(trackID.description, at: 1, to: insertTrack)
                    try Self.bind(discID.description, at: 2, to: insertTrack)
                    try Self.bind(Int64(trackNumber), at: 3, to: insertTrack)
                    try Self.bind(candidate.title, at: 4, to: insertTrack)
                    try Self.bind(candidate.metadata.durationMilliseconds.map(Int64.init), at: 5, to: insertTrack)
                    try Self.stepDone(insertTrack, connection: connection)
                    try Self.insertImportedAsset(candidate: candidate, trackID: trackID, rootID: rootID, availability: availability, on: connection)
                }
                let updateAlbum = try Self.prepare("UPDATE album SET disc_count = ?, updated_at = ? WHERE id = ?;", on: connection)
                defer { sqlite3_finalize(updateAlbum) }
                try Self.bind(Int64(max(1, Set(context.candidates.map(\.discNumber)).count)), at: 1, to: updateAlbum)
                try Self.bind(Self.milliseconds(Date()), at: 2, to: updateAlbum)
                try Self.bind(albumID.description, at: 3, to: updateAlbum)
                try Self.stepDone(updateAlbum, connection: connection)

            case .attachToExistingTracks:
                for pair in preview.pairs {
                    guard let candidate = candidatesByID[pair.candidateID], let trackID = pair.catalogueTrackID else {
                        throw DatabaseError.invalidOperation("The attachment preview no longer matches the catalogue. Rescan and review it again.")
                    }
                    try Self.insertImportedAsset(candidate: candidate, trackID: trackID, rootID: rootID, availability: availability, on: connection)
                }
            }

            let now = Self.milliseconds(Date())
            let confirm = try Self.prepare("UPDATE import_release_proposal SET status = ?, created_album_id = ?, confirmed_at = ?, updated_at = ? WHERE id = ? AND created_album_id IS NULL;", on: connection)
            defer { sqlite3_finalize(confirm) }
            try Self.bind(ImportProposalStatus.approved.rawValue, at: 1, to: confirm)
            try Self.bind(albumID.description, at: 2, to: confirm)
            try Self.bind(now, at: 3, to: confirm)
            try Self.bind(now, at: 4, to: confirm)
            try Self.bind(proposalID.uuidString.lowercased(), at: 5, to: confirm)
            try Self.stepDone(confirm, connection: connection)
            guard try sqlite3_changes(connection) == 1 else {
                throw DatabaseError.invalidOperation("The proposal changed while it was being attached. Review it again.")
            }
            try incrementRevision(changes: [
                .init(entityType: "import_release_proposal", entityID: proposalID.uuidString.lowercased(), fieldName: "attached_album_id", oldValue: nil, newValue: albumID.description, source: "mac-import")
            ])
            result = albumID
        }
        guard let result else { throw DatabaseError.notFound("Import release proposal") }
        return result
    }

    public func confirmImportReleaseProposal(_ proposalID: UUID) throws -> AlbumID {
        var result: AlbumID?
        try transaction {
            let proposal = try Self.prepare("SELECT proposal.batch_id, proposal.title, proposal.disc_count, proposal.status, proposal.created_album_id, batch.storage_root_id, proposal.country_code, proposal.catalogue_number, proposal.artist FROM import_release_proposal proposal JOIN import_batch batch ON batch.id = proposal.batch_id WHERE proposal.id = ?;", on: connection)
            defer { sqlite3_finalize(proposal) }; try Self.bind(proposalID.uuidString.lowercased(), at: 1, to: proposal)
            guard sqlite3_step(proposal) == SQLITE_ROW, let rawBatch = Self.text(at: 0, from: proposal), let batchUUID = UUID(uuidString: rawBatch), let title = Self.text(at: 1, from: proposal), let rawStatus = Self.text(at: 3, from: proposal) else { throw DatabaseError.notFound("Import release proposal") }
            if let rawAlbum = Self.text(at: 4, from: proposal), let albumUUID = UUID(uuidString: rawAlbum) { result = .init(rawValue: albumUUID); return }
            guard rawStatus == ImportProposalStatus.proposed.rawValue || rawStatus == ImportProposalStatus.approved.rawValue else { throw DatabaseError.invalidOperation("Only a proposed or approved release can create catalogue records.") }
            guard let rawRoot = Self.text(at: 5, from: proposal), let rootUUID = UUID(uuidString: rawRoot) else { throw DatabaseError.notFound("Storage root") }
            let batchID = ImportBatchID(rawValue: batchUUID); let rootID = StorageRootID(rawValue: rootUUID); let albumID = AlbumID(); let now = Self.milliseconds(Date()); let proposalArtist = Self.text(at: 8, from: proposal)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let album = try Self.prepare("INSERT INTO album (id, title, country_code, catalogue_number, disc_count, has_cd, created_at, updated_at) VALUES (?, ?, ?, ?, ?, 0, ?, ?);", on: connection)
            defer { sqlite3_finalize(album) }; try Self.bind(albumID.description, at: 1, to: album); try Self.bind(title, at: 2, to: album); try Self.bind(Self.text(at: 6, from: proposal), at: 3, to: album); try Self.bind(Self.text(at: 7, from: proposal), at: 4, to: album); try Self.bind(Self.int(at: 2, from: proposal) ?? 1, at: 5, to: album); try Self.bind(now, at: 6, to: album); try Self.bind(now, at: 7, to: album); try Self.stepDone(album, connection: connection)
            let candidates = try Self.prepare("SELECT id, proposed_payload, metadata_payload FROM import_candidate WHERE batch_id = ? AND proposal_id = ? ORDER BY rowid;", on: connection)
            defer { sqlite3_finalize(candidates) }; try Self.bind(batchID.description, at: 1, to: candidates); try Self.bind(proposalID.uuidString.lowercased(), at: 2, to: candidates)
            var discs: [Int: DiscID] = [:]
            var releaseYear: Int?
            while sqlite3_step(candidates) == SQLITE_ROW {
                guard let payloadData = Self.data(at: 1, from: candidates), let payload = try? JSONDecoder().decode(ImportCandidatePayload.self, from: payloadData), let metadataData = Self.data(at: 2, from: candidates), let metadata = try? JSONDecoder().decode(EmbeddedMetadataPayload.self, from: metadataData) else { continue }
                let discNumber = max(1, metadata.discNumber ?? 1)
                let discID: DiscID
                if let existing = discs[discNumber] { discID = existing }
                else {
                    discID = DiscID(); discs[discNumber] = discID
                    let insertDisc = try Self.prepare("INSERT INTO disc (id, album_id, number) VALUES (?, ?, ?);", on: connection)
                    defer { sqlite3_finalize(insertDisc) }; try Self.bind(discID.description, at: 1, to: insertDisc); try Self.bind(albumID.description, at: 2, to: insertDisc); try Self.bind(Int64(discNumber), at: 3, to: insertDisc); try Self.stepDone(insertDisc, connection: connection)
                }
                let trackID = TrackID()
                if releaseYear == nil { releaseYear = metadata.releaseYear }
                let trackNumber = try Self.importedTrackNumber(
                    preferredNumber: metadata.trackNumber,
                    discID: discID,
                    on: connection,
                )
                let insertTrack = try Self.prepare("INSERT INTO track (id, disc_id, number, title, duration_ms) VALUES (?, ?, ?, ?, ?);", on: connection)
                defer { sqlite3_finalize(insertTrack) }; try Self.bind(trackID.description, at: 1, to: insertTrack); try Self.bind(discID.description, at: 2, to: insertTrack); try Self.bind(Int64(trackNumber), at: 3, to: insertTrack); try Self.bind(metadata.title ?? payload.fileName, at: 4, to: insertTrack); try Self.bind(metadata.durationMilliseconds.map(Int64.init), at: 5, to: insertTrack); try Self.stepDone(insertTrack, connection: connection)
                let rootStatus = try Self.prepare("SELECT status FROM storage_root WHERE id = ?;", on: connection)
                defer { sqlite3_finalize(rootStatus) }; try Self.bind(rootID.description, at: 1, to: rootStatus); guard sqlite3_step(rootStatus) == SQLITE_ROW else { throw DatabaseError.notFound("Storage root") }
                let availability = Self.text(at: 0, from: rootStatus) == StorageRootStatus.available.rawValue ? DigitalAssetAvailability.available.rawValue : DigitalAssetAvailability.rootOffline.rawValue
                let asset = try Self.prepare("INSERT INTO digital_asset (id, track_id, storage_root_id, relative_path, file_size, modified_at, duration_ms, codec, container, sample_rate_hz, bit_depth, channel_count, origin, availability, embedded_metadata_payload, cue_start_ms, cue_end_ms) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);", on: connection)
                defer { sqlite3_finalize(asset) }; try Self.bind(DigitalAssetID().description, at: 1, to: asset); try Self.bind(trackID.description, at: 2, to: asset); try Self.bind(rootID.description, at: 3, to: asset); try Self.bind(payload.relativePath, at: 4, to: asset); try Self.bind(payload.fileSize, at: 5, to: asset); try Self.bind(payload.modifiedAt.map(Self.milliseconds), at: 6, to: asset); try Self.bind(metadata.durationMilliseconds.map(Int64.init), at: 7, to: asset); try Self.bind(metadata.codec, at: 8, to: asset); try Self.bind(URL(fileURLWithPath: payload.relativePath).pathExtension.lowercased(), at: 9, to: asset); try Self.bind(metadata.sampleRateHz.map(Int64.init), at: 10, to: asset); try Self.bind(metadata.bitDepth.map(Int64.init), at: 11, to: asset); try Self.bind(metadata.channelCount.map(Int64.init), at: 12, to: asset); try Self.bind(DigitalAssetOrigin.localOther.rawValue, at: 13, to: asset); try Self.bind(availability, at: 14, to: asset); try Self.bind(try JSONEncoder().encode(metadata), at: 15, to: asset); try Self.bind(payload.cueStartMilliseconds.map(Int64.init), at: 16, to: asset); try Self.bind(payload.cueEndMilliseconds.map(Int64.init), at: 17, to: asset); try Self.stepDone(asset, connection: connection)
            }
            guard !discs.isEmpty else { throw DatabaseError.invalidOperation("The proposal has no readable metadata candidates.") }
            if let releaseYear {
                let updateYear = try Self.prepare("UPDATE album SET release_year = ? WHERE id = ?;", on: connection)
                defer { sqlite3_finalize(updateYear) }; try Self.bind(Int64(releaseYear), at: 1, to: updateYear); try Self.bind(albumID.description, at: 2, to: updateYear); try Self.stepDone(updateYear, connection: connection)
            }
            if let proposalArtist, !proposalArtist.isEmpty { try Self.addImportedAlbumArtist(named: proposalArtist, to: albumID, on: connection) }
            let confirm = try Self.prepare("UPDATE import_release_proposal SET status = ?, created_album_id = ?, confirmed_at = ?, updated_at = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(confirm) }; try Self.bind(ImportProposalStatus.approved.rawValue, at: 1, to: confirm); try Self.bind(albumID.description, at: 2, to: confirm); try Self.bind(now, at: 3, to: confirm); try Self.bind(now, at: 4, to: confirm); try Self.bind(proposalID.uuidString.lowercased(), at: 5, to: confirm); try Self.stepDone(confirm, connection: connection)
            try incrementRevision(); result = albumID
        }
        guard let result else { throw DatabaseError.notFound("Import release proposal") }
        return result
    }

    public func libraryHealthIssues() throws -> [LibraryHealthIssue] {
        let statement = try Self.prepare("SELECT album.id, album.title, track.id, digital_asset.availability, storage_root.status FROM album JOIN disc ON disc.album_id = album.id JOIN track ON track.disc_id = disc.id LEFT JOIN digital_asset ON digital_asset.track_id = track.id LEFT JOIN storage_root ON storage_root.id = digital_asset.storage_root_id WHERE album.deleted_at IS NULL ORDER BY album.title;", on: connection)
        defer { sqlite3_finalize(statement) }
        struct HealthRow { var title: String; var assets: [TrackID: [DigitalAssetAvailability]] }
        var albums: [AlbumID: HealthRow] = [:]
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let rawAlbum = Self.text(at: 0, from: statement), let albumUUID = UUID(uuidString: rawAlbum), let rawTrack = Self.text(at: 2, from: statement), let trackUUID = UUID(uuidString: rawTrack) else { throw DatabaseError.invalidIdentifier("Library health") }
            let albumID = AlbumID(rawValue: albumUUID); let trackID = TrackID(rawValue: trackUUID)
            var row = albums[albumID] ?? .init(title: Self.text(at: 1, from: statement) ?? "", assets: [:])
            if let rawAvailability = Self.text(at: 3, from: statement), let stored = DigitalAssetAvailability(rawValue: rawAvailability) {
                let rootOffline = Self.text(at: 4, from: statement).flatMap(StorageRootStatus.init(rawValue:)) != .available
                row.assets[trackID, default: []].append(rootOffline ? .rootOffline : stored)
            } else { row.assets[trackID, default: []] = [] }
            albums[albumID] = row
        }
        var issues: [LibraryHealthIssue] = []
        for (albumID, row) in albums {
            let summary = DigitalAvailabilitySummary.derive(expectedTrackCount: row.assets.count, assetsByTrack: Array(row.assets.values))
            switch summary.status {
            case .broken: issues.append(.init(kind: .missing, albumID: albumID, albumTitle: row.title, detail: "One or more tracks have no usable file."))
            case .offline: issues.append(.init(kind: .offline, albumID: albumID, albumTitle: row.title, detail: "The storage root is currently offline."))
            case .partial: issues.append(.init(kind: .partial, albumID: albumID, albumTitle: row.title, detail: "\(summary.availableTrackCount) of \(summary.expectedTrackCount) tracks are available."))
            default: break
            }
        }
        let artworkStatement = try Self.prepare("SELECT id, title FROM album WHERE deleted_at IS NULL AND NOT EXISTS (SELECT 1 FROM artwork WHERE artwork.owner_type = 'album' AND artwork.owner_id = album.id AND artwork.role = 'front' AND artwork.is_selected = 1) ORDER BY title;", on: connection)
        defer { sqlite3_finalize(artworkStatement) }
        while sqlite3_step(artworkStatement) == SQLITE_ROW {
            guard let rawID = Self.text(at: 0, from: artworkStatement), let id = UUID(uuidString: rawID) else { throw DatabaseError.invalidIdentifier("Library health artwork album") }
            issues.append(.init(kind: .missingArtwork, albumID: .init(rawValue: id), albumTitle: Self.text(at: 1, from: artworkStatement) ?? "", detail: "No front artwork is selected. Open this album to choose artwork."))
        }
        return issues.sorted {
            let titleOrder = $0.albumTitle.localizedCaseInsensitiveCompare($1.albumTitle)
            if titleOrder != .orderedSame { return titleOrder == .orderedAscending }
            if $0.kind.repairPriority != $1.kind.repairPriority { return $0.kind.repairPriority < $1.kind.repairPriority }
            return $0.albumID.description < $1.albumID.description
        }
    }

    /// Catalogue-only readiness; never probes a source file while rendering UI.
    public func availableTrackIDs(albumID: AlbumID) throws -> Set<TrackID> {
        let statement = try Self.prepare("SELECT DISTINCT t.id FROM track t JOIN disc d ON d.id = t.disc_id JOIN digital_asset a ON a.track_id = t.id JOIN storage_root r ON r.id = a.storage_root_id WHERE d.album_id = ? AND a.availability = 'available' AND r.status = 'available';", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(albumID.description, at: 1, to: statement)
        var result: Set<TrackID> = []
        var status = sqlite3_step(statement)
        while status == SQLITE_ROW {
            guard let raw = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: raw) else { throw DatabaseError.invalidIdentifier("Track") }
            result.insert(.init(rawValue: uuid))
            status = sqlite3_step(statement)
        }
        guard status == SQLITE_DONE else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
        return result
    }

    public func playbackAsset(trackID: TrackID) throws -> PlaybackAssetReference? {
        let statement = try Self.prepare("SELECT track.title, digital_asset.storage_root_id, digital_asset.relative_path, digital_asset.availability, digital_asset.cue_start_ms, digital_asset.cue_end_ms FROM track JOIN digital_asset ON digital_asset.track_id = track.id WHERE track.id = ? ORDER BY digital_asset.id LIMIT 1;", on: connection)
        defer { sqlite3_finalize(statement) }; try Self.bind(trackID.description, at: 1, to: statement)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        guard let rawRoot = Self.text(at: 1, from: statement), let rootUUID = UUID(uuidString: rawRoot), let rawAvailability = Self.text(at: 3, from: statement), let availability = DigitalAssetAvailability(rawValue: rawAvailability) else { throw DatabaseError.invalidIdentifier("Playback asset") }
        return .init(trackID: trackID, title: Self.text(at: 0, from: statement) ?? "", storageRootID: .init(rawValue: rootUUID), relativePath: Self.text(at: 2, from: statement) ?? "", availability: availability, cueStartMilliseconds: Self.int(at: 4, from: statement).map(Int.init), cueEndMilliseconds: Self.int(at: 5, from: statement).map(Int.init))
    }

    public func embeddedMetadata(trackID: TrackID) throws -> EmbeddedMetadataPayload? {
        let statement = try Self.prepare("SELECT embedded_metadata_payload FROM digital_asset WHERE track_id = ? ORDER BY id LIMIT 1;", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(trackID.description, at: 1, to: statement)
        guard sqlite3_step(statement) == SQLITE_ROW, let data = Self.data(at: 0, from: statement) else { return nil }
        return try? JSONDecoder().decode(EmbeddedMetadataPayload.self, from: data)
    }

    public func lyrics(trackID: TrackID) throws -> [LyricsEntry] {
        let statement = try Self.prepare("SELECT id, language, kind, text, source, provider_id, is_user_edited FROM lyrics WHERE track_id = ? ORDER BY language, kind;", on: connection)
        defer { sqlite3_finalize(statement) }; try Self.bind(trackID.description, at: 1, to: statement)
        var values: [LyricsEntry] = []
        var status = sqlite3_step(statement)
        while status == SQLITE_ROW {
            guard let rawID = Self.text(at: 0, from: statement), let id = UUID(uuidString: rawID), let kindRaw = Self.text(at: 2, from: statement), let kind = LyricsKind(rawValue: kindRaw), let text = Self.text(at: 3, from: statement), let source = Self.text(at: 4, from: statement) else { throw DatabaseError.invalidIdentifier("Lyrics") }
            values.append(.init(id: id, trackID: trackID, language: Self.text(at: 1, from: statement), kind: kind, text: text, source: source, providerID: Self.text(at: 5, from: statement), isUserEdited: Self.int(at: 6, from: statement) != 0))
            status = sqlite3_step(statement)
        }
        guard status == SQLITE_DONE else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
        return values
    }

    /// One read for all active album/track role edges; UNION removes duplicate credits.
    public func contributorAlbumRoles() throws -> [ContributorAlbumRole] {
        let statement = try Self.prepare("""
            SELECT ac.contributor_id, ac.album_id, ac.role FROM album_contributor ac
            JOIN album a ON a.id = ac.album_id WHERE a.deleted_at IS NULL
            UNION
            SELECT tc.contributor_id, d.album_id, tc.role FROM track_contributor tc
            JOIN track t ON t.id = tc.track_id JOIN disc d ON d.id = t.disc_id
            JOIN album a ON a.id = d.album_id WHERE a.deleted_at IS NULL;
            """, on: connection)
        defer { sqlite3_finalize(statement) }
        var values: [ContributorAlbumRole] = []
        var status = sqlite3_step(statement)
        while status == SQLITE_ROW {
            guard let contributor = Self.text(at: 0, from: statement).flatMap(UUID.init(uuidString:)),
                  let album = Self.text(at: 1, from: statement).flatMap(UUID.init(uuidString:)),
                  let role = Self.text(at: 2, from: statement).flatMap(ContributorRole.init(rawValue:)) else { throw DatabaseError.invalidIdentifier("Contributor role summary") }
            values.append(.init(contributorID: ContributorID(rawValue: contributor), albumID: AlbumID(rawValue: album), role: role))
            status = sqlite3_step(statement)
        }
        guard status == SQLITE_DONE else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
        return values
    }

    public func saveLyrics(_ entry: LyricsEntry) throws {
        try transaction {
            guard try track(id: entry.trackID) != nil else { throw DatabaseError.notFound("Track") }
            let owner = try Self.prepare("SELECT track_id FROM lyrics WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(owner) }
            try Self.bind(entry.id.uuidString, at: 1, to: owner)
            let result = sqlite3_step(owner)
            guard result == SQLITE_DONE || result == SQLITE_ROW else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
            guard result == SQLITE_DONE || (result == SQLITE_ROW && Self.text(at: 0, from: owner) == entry.trackID.description) else {
                throw DatabaseError.invalidOperation("Lyrics cannot be reassigned to another track.")
            }
            let statement = try Self.prepare("INSERT INTO lyrics (id, track_id, language, kind, text, source, provider_id, is_user_edited) VALUES (?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT(id) DO UPDATE SET language = excluded.language, kind = excluded.kind, text = excluded.text, source = excluded.source, provider_id = excluded.provider_id, is_user_edited = excluded.is_user_edited;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(entry.id.uuidString, at: 1, to: statement); try Self.bind(entry.trackID.description, at: 2, to: statement); try Self.bind(entry.language, at: 3, to: statement); try Self.bind(entry.kind.rawValue, at: 4, to: statement); try Self.bind(entry.text, at: 5, to: statement); try Self.bind(entry.source, at: 6, to: statement); try Self.bind(entry.providerID, at: 7, to: statement); try Self.bind(entry.isUserEdited ? 1 : 0, at: 8, to: statement); try Self.stepDone(statement, connection: connection); try incrementRevision()
        }
    }

    public func deleteLyrics(_ id: UUID) throws {
        try transaction { let statement = try Self.prepare("DELETE FROM lyrics WHERE id = ?;", on: connection); defer { sqlite3_finalize(statement) }; try Self.bind(id.uuidString, at: 1, to: statement); try Self.stepDone(statement, connection: connection); try incrementRevision() }
    }

    public func softDeleteAlbum(_ id: AlbumID) throws {
        try transaction { let statement = try Self.prepare("UPDATE album SET deleted_at = ?, updated_at = ? WHERE id = ? AND deleted_at IS NULL;", on: connection); defer { sqlite3_finalize(statement) }; let now = Self.milliseconds(Date()); try Self.bind(now, at: 1, to: statement); try Self.bind(now, at: 2, to: statement); try Self.bind(id.description, at: 3, to: statement); try Self.stepDone(statement, connection: connection); guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Album") }; try incrementRevision() }
    }
    public func restoreAlbum(_ id: AlbumID) throws {
        try transaction { let statement = try Self.prepare("UPDATE album SET deleted_at = NULL, updated_at = ? WHERE id = ? AND deleted_at IS NOT NULL;", on: connection); defer { sqlite3_finalize(statement) }; try Self.bind(Self.milliseconds(Date()), at: 1, to: statement); try Self.bind(id.description, at: 2, to: statement); try Self.stepDone(statement, connection: connection); guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Deleted album") }; try incrementRevision() }
    }
    public func permanentlyDeleteAlbum(_ id: AlbumID) throws {
        try transaction {
            guard try Self.exists("SELECT 1 FROM album WHERE id = ? AND deleted_at IS NOT NULL;", value: id.description, on: connection) else { throw DatabaseError.notFound("Deleted album") }
            guard !(try Self.exists("SELECT 1 FROM box_set_album WHERE album_id = ?;", value: id.description, on: connection)) else { throw DatabaseError.invalidOperation("Remove this album from its box set before permanently deleting it.") }
            guard !(try Self.exists("SELECT 1 FROM playlist_item JOIN track ON track.id = playlist_item.track_id JOIN disc ON disc.id = track.disc_id WHERE disc.album_id = ?;", value: id.description, on: connection)) else { throw DatabaseError.invalidOperation("Remove this album's tracks from playlists before permanently deleting it.") }
            let deleteArtwork = try Self.prepare("DELETE FROM artwork WHERE owner_type = 'album' AND owner_id = ?;", on: connection)
            defer { sqlite3_finalize(deleteArtwork) }
            try Self.bind(id.description, at: 1, to: deleteArtwork)
            try Self.stepDone(deleteArtwork, connection: connection)
            let deleteIdentifiers = try Self.prepare("DELETE FROM external_identifier WHERE owner_type = 'album' AND owner_id = ?;", on: connection)
            defer { sqlite3_finalize(deleteIdentifiers) }
            try Self.bind(id.description, at: 1, to: deleteIdentifiers)
            try Self.stepDone(deleteIdentifiers, connection: connection)
            let deleteAssets = try Self.prepare("DELETE FROM digital_asset WHERE track_id IN (SELECT track.id FROM track JOIN disc ON disc.id = track.disc_id WHERE disc.album_id = ?);", on: connection)
            defer { sqlite3_finalize(deleteAssets) }
            try Self.bind(id.description, at: 1, to: deleteAssets)
            try Self.stepDone(deleteAssets, connection: connection)
            let deleteAlbum = try Self.prepare("DELETE FROM album WHERE id = ? AND deleted_at IS NOT NULL;", on: connection)
            defer { sqlite3_finalize(deleteAlbum) }
            try Self.bind(id.description, at: 1, to: deleteAlbum)
            try Self.stepDone(deleteAlbum, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Deleted album") }
            try incrementRevision()
        }
    }
    public func deletedAlbums() throws -> [Album] {
        let statement = try Self.prepare(Self.albumSelect + " WHERE deleted_at IS NOT NULL ORDER BY deleted_at DESC;", on: connection)
        defer { sqlite3_finalize(statement) }
        var values: [Album] = []
        while sqlite3_step(statement) == SQLITE_ROW { values.append(try Self.album(from: statement)) }
        return values
    }
    public func catalogueExportJSON() throws -> String {
        let albums = try self.albums()
        let digitalAlbumIDs = try albumIDsWithDigitalAssets()
        let rows: [[String: Any]] = try albums.map {
            var row: [String: Any] = [
                "id": $0.id.description,
                "title": $0.title,
                "hasCD": $0.hasCD,
                "hasDigital": digitalAlbumIDs.contains($0.id.description)
            ]
            if let editionLabel = $0.editionLabel, !editionLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { row["editionLabel"] = editionLabel }
            if let releaseYear = $0.releaseYear { row["releaseYear"] = releaseYear }
            if let catalogueNumber = $0.catalogueNumber, !catalogueNumber.isEmpty { row["catalogueNumber"] = catalogueNumber }
            if let rating = $0.rating { row["rating"] = rating }
            row["discs"] = try snapshotDiscRows(albumID: $0.id)
            return row
        }
        let data = try JSONSerialization.data(withJSONObject: ["format": "music-library-json", "schemaVersion": try schemaVersion(), "catalogueRevision": try currentRevision(), "albums": rows], options: [.prettyPrinted, .sortedKeys]); return String(decoding: data, as: UTF8.self)
    }
    public func catalogueExportCSV() throws -> String {
        let header = ["id", "title", "edition_label", "release_year", "country_code", "catalogue_number", "has_cd", "digital_availability"]
        let digital = try albumIDsWithDigitalAssets()
        let rows = try albums().map { album in
            [album.id.description, album.title, album.editionLabel ?? "", album.releaseYear.map(String.init) ?? "", album.countryCode ?? "", album.catalogueNumber ?? "", album.hasCD ? "true" : "false", digital.contains(album.id.description) ? "available" : "none"]
                .map(Self.csvValue).joined(separator: ",")
        }
        return ([header.map(Self.csvValue).joined(separator: ",")] + rows).joined(separator: "\n") + "\n"
    }
    /// iPad snapshots intentionally contain only assets from NAS / iPad roots.
    /// The full export remains available for the Mac's own backup/export workflow.
    public func publicationRevisionAndJSON() throws -> (Int64, String) {
        let includedIDs = try albumIDs(withAssetsIn: .nasPublished)
        return (try currentRevision(), try publicationJSON(including: includedIDs))
    }

    public func publicationArtworkCapture() throws -> (revision: Int64, json: String, selectedFrontPaths: [AlbumID: String]) {
        let includedIDs = try albumIDs(withAssetsIn: .nasPublished)
        return (
            try currentRevision(), try publicationJSON(including: includedIDs),
            try selectedFrontArtworkPaths().filter { includedIDs.contains($0.key) }
        )
    }

    private func publicationJSON(including includedIDs: Set<AlbumID>) throws -> String {
        let albums = try self.albums().filter { includedIDs.contains($0.id) }
        let digitalAlbumIDs = try albumIDsWithDigitalAssets()
        let artists = try albumArtistNames()
        let rows: [[String: Any]] = try albums.map {
            var row: [String: Any] = ["id": $0.id.description, "title": $0.title, "hasCD": $0.hasCD, "hasDigital": digitalAlbumIDs.contains($0.id.description)]
            if let editionLabel = $0.editionLabel, !editionLabel.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { row["editionLabel"] = editionLabel }
            if let releaseYear = $0.releaseYear { row["releaseYear"] = releaseYear }
            if let catalogueNumber = $0.catalogueNumber, !catalogueNumber.isEmpty { row["catalogueNumber"] = catalogueNumber }
            if let rating = $0.rating { row["rating"] = rating }
            if let names = artists[$0.id], !names.isEmpty { row["albumArtist"] = names.joined(separator: ", ") }
            row["discs"] = try snapshotDiscRows(albumID: $0.id, assetScope: .nasPublished)
            return row
        }
        // The v1 companion payload has its own compatibility version. Full
        // catalogue exports still report the underlying SQLite schema.
        let catalogue: [String: Any] = [
            "format": "music-library-json", "schemaVersion": 10, "catalogueRevision": try currentRevision(),
            "albums": rows, "playbackRoots": try snapshotPlaybackRootRows(scope: .nasPublished)
        ]
        let data = try JSONSerialization.data(withJSONObject: catalogue, options: [.prettyPrinted, .sortedKeys])
        return String(decoding: data, as: UTF8.self)
    }

    private func snapshotPlaybackRootRows(scope: StorageRootScope) throws -> [[String: String]] {
        let statement = try Self.prepare("SELECT id, display_name FROM storage_root WHERE scope = ? ORDER BY display_name COLLATE NOCASE, id;", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(scope.rawValue, at: 1, to: statement)
        var rows: [[String: String]] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = Self.text(at: 0, from: statement) else { continue }
            var row = ["id": id]
            if let name = Self.text(at: 1, from: statement)?.trimmingCharacters(in: .whitespacesAndNewlines),
               !name.isEmpty, !name.hasPrefix("/"), !name.hasPrefix("~/"),
               !name.lowercased().hasPrefix("file:") {
                row["displayName"] = name
            }
            rows.append(row)
        }
        return rows
    }

    private func albumIDsWithDigitalAssets() throws -> Set<String> {
        let statement = try Self.prepare("SELECT DISTINCT disc.album_id FROM digital_asset JOIN track ON track.id = digital_asset.track_id JOIN disc ON disc.id = track.disc_id;", on: connection)
        defer { sqlite3_finalize(statement) }
        var values = Set<String>()
        while sqlite3_step(statement) == SQLITE_ROW {
            if let id = Self.text(at: 0, from: statement) { values.insert(id) }
        }
        return values
    }

    private func snapshotDiscRows(albumID: AlbumID, assetScope: StorageRootScope? = nil) throws -> [[String: Any]] {
        try discs(albumID: albumID).compactMap { disc in
            let tracks = try snapshotTrackRows(discID: disc.id, assetScope: assetScope)
            guard !tracks.isEmpty || assetScope == nil else { return nil }
            var row: [String: Any] = ["id": disc.id.description, "number": disc.number, "tracks": tracks]
            if let title = disc.title, !title.isEmpty { row["title"] = title }
            return row
        }
    }

    private func snapshotTrackRows(discID: DiscID, assetScope: StorageRootScope? = nil) throws -> [[String: Any]] {
        try tracks(discID: discID).compactMap { track in
            let assets = try snapshotAssetRows(trackID: track.id, assetScope: assetScope)
            guard !assets.isEmpty || assetScope == nil else { return nil }
            var row: [String: Any] = ["id": track.id.description, "number": track.number, "title": track.title, "assets": assets]
            if let durationMilliseconds = track.durationMilliseconds { row["durationMilliseconds"] = durationMilliseconds }
            if let rating = track.rating { row["rating"] = rating }
            return row
        }
    }

    private func snapshotAssetRows(trackID: TrackID, assetScope: StorageRootScope? = nil) throws -> [[String: Any]] {
        let statement = try Self.prepare("SELECT digital_asset.storage_root_id, digital_asset.relative_path, digital_asset.availability, storage_root.status FROM digital_asset JOIN storage_root ON storage_root.id = digital_asset.storage_root_id WHERE digital_asset.track_id = ? AND (? IS NULL OR storage_root.scope = ?) ORDER BY digital_asset.id;", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(trackID.description, at: 1, to: statement); try Self.bind(assetScope?.rawValue, at: 2, to: statement); try Self.bind(assetScope?.rawValue, at: 3, to: statement)
        var rows: [[String: Any]] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let rootID = Self.text(at: 0, from: statement), let relativePath = Self.text(at: 1, from: statement) else { continue }
            let stored = Self.text(at: 2, from: statement) ?? "invalid"
            let rootOffline = Self.text(at: 3, from: statement) != StorageRootStatus.available.rawValue
            rows.append(["storageRootID": rootID, "relativePath": relativePath, "availability": rootOffline ? DigitalAssetAvailability.rootOffline.rawValue : stored])
        }
        return rows
    }

    public func recordAssetFingerprint(_ assetID: DigitalAssetID, contentHash: String, quickSignature: String) throws {
        try transaction { let statement = try Self.prepare("UPDATE digital_asset SET content_hash = ?, quick_signature = ? WHERE id = ?;", on: connection); defer { sqlite3_finalize(statement) }; try Self.bind(contentHash, at: 1, to: statement); try Self.bind(quickSignature, at: 2, to: statement); try Self.bind(assetID.description, at: 3, to: statement); try Self.stepDone(statement, connection: connection); guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Digital asset") } }
    }
    public func updateAssetAvailability(_ assetID: DigitalAssetID, to availability: DigitalAssetAvailability) throws {
        let statement = try Self.prepare("UPDATE digital_asset SET availability = ? WHERE id = ?;", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(availability.rawValue, at: 1, to: statement)
        try Self.bind(assetID.description, at: 2, to: statement)
        try Self.stepDone(statement, connection: connection)
        guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Digital asset") }
    }
    public func duplicateAssets() throws -> [AssetDuplicate] {
        let statement = try Self.prepare("SELECT content_hash, group_concat(relative_path, '|') FROM digital_asset WHERE content_hash IS NOT NULL GROUP BY content_hash HAVING COUNT(*) > 1;", on: connection); defer { sqlite3_finalize(statement) }; var values: [AssetDuplicate] = []
        while sqlite3_step(statement) == SQLITE_ROW { guard let hash = Self.text(at: 0, from: statement) else { continue }; values.append(.init(contentHash: hash, paths: (Self.text(at: 1, from: statement) ?? "").split(separator: "|").map(String.init))) }
        return values
    }
    public func proposeRelink(assetID: DigitalAssetID, proposedRelativePath: String) throws -> AssetRelinkProposal {
        let trimmedPath = proposedRelativePath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPath.isEmpty else { throw DatabaseError.invalidOperation("A replacement file path is required.") }
        var current = ""
        var proposalID = UUID()
        try transaction {
            let source = try Self.prepare("SELECT relative_path FROM digital_asset WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(source) }
            try Self.bind(assetID.description, at: 1, to: source)
            guard sqlite3_step(source) == SQLITE_ROW else { throw DatabaseError.notFound("Digital asset") }
            current = Self.text(at: 0, from: source) ?? ""
            guard current != trimmedPath else { throw DatabaseError.invalidOperation("The replacement file is already the catalogue path for this asset.") }

            let insert = try Self.prepare("INSERT OR IGNORE INTO asset_relink_proposal (id, asset_id, proposed_relative_path, created_at) VALUES (?, ?, ?, ?);", on: connection)
            defer { sqlite3_finalize(insert) }
            try Self.bind(proposalID.uuidString.lowercased(), at: 1, to: insert)
            try Self.bind(assetID.description, at: 2, to: insert)
            try Self.bind(trimmedPath, at: 3, to: insert)
            try Self.bind(Self.milliseconds(Date()), at: 4, to: insert)
            try Self.stepDone(insert, connection: connection)

            let existing = try Self.prepare("SELECT id FROM asset_relink_proposal WHERE asset_id = ? AND proposed_relative_path = ?;", on: connection)
            defer { sqlite3_finalize(existing) }
            try Self.bind(assetID.description, at: 1, to: existing)
            try Self.bind(trimmedPath, at: 2, to: existing)
            guard sqlite3_step(existing) == SQLITE_ROW, let rawID = Self.text(at: 0, from: existing), let id = UUID(uuidString: rawID) else { throw DatabaseError.invalidIdentifier("asset_relink_proposal") }
            proposalID = id
        }
        return .init(id: proposalID, assetID: assetID, currentPath: current, proposedPath: trimmedPath)
    }
    public func storageRootID(for assetID: DigitalAssetID) throws -> StorageRootID {
        let statement = try Self.prepare("SELECT storage_root_id FROM digital_asset WHERE id = ?;", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(assetID.description, at: 1, to: statement)
        guard sqlite3_step(statement) == SQLITE_ROW, let rawID = Self.text(at: 0, from: statement), let id = UUID(uuidString: rawID) else { throw DatabaseError.notFound("Digital asset") }
        return .init(rawValue: id)
    }
    public func relinkProposals() throws -> [AssetRelinkProposal] {
        let statement = try Self.prepare("SELECT asset_relink_proposal.id, asset_relink_proposal.asset_id, digital_asset.relative_path, asset_relink_proposal.proposed_relative_path FROM asset_relink_proposal JOIN digital_asset ON digital_asset.id = asset_relink_proposal.asset_id ORDER BY asset_relink_proposal.created_at DESC;", on: connection)
        defer { sqlite3_finalize(statement) }
        var values: [AssetRelinkProposal] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let rawID = Self.text(at: 0, from: statement), let id = UUID(uuidString: rawID), let rawAsset = Self.text(at: 1, from: statement), let asset = UUID(uuidString: rawAsset) else { continue }
            values.append(.init(id: id, assetID: .init(rawValue: asset), currentPath: Self.text(at: 2, from: statement) ?? "", proposedPath: Self.text(at: 3, from: statement) ?? ""))
        }
        return values
    }
    public func applyRelinkProposal(_ id: UUID) throws {
        try transaction {
            let proposal = try Self.prepare("SELECT asset_id, proposed_relative_path FROM asset_relink_proposal WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(proposal) }
            try Self.bind(id.uuidString.lowercased(), at: 1, to: proposal)
            guard sqlite3_step(proposal) == SQLITE_ROW, let assetID = Self.text(at: 0, from: proposal), let path = Self.text(at: 1, from: proposal) else { throw DatabaseError.notFound("Relink proposal") }
            let update = try Self.prepare("UPDATE digital_asset SET relative_path = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(update) }
            try Self.bind(path, at: 1, to: update); try Self.bind(assetID, at: 2, to: update); try Self.stepDone(update, connection: connection)
            let delete = try Self.prepare("DELETE FROM asset_relink_proposal WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(delete) }
            try Self.bind(id.uuidString.lowercased(), at: 1, to: delete); try Self.stepDone(delete, connection: connection)
            try incrementRevision()
        }
    }
    public func discardRelinkProposal(_ id: UUID) throws {
        let statement = try Self.prepare("DELETE FROM asset_relink_proposal WHERE id = ?;", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(id.uuidString.lowercased(), at: 1, to: statement)
        try Self.stepDone(statement, connection: connection)
        guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Relink proposal") }
    }
    public func digitalAssetIDs(albumID: AlbumID) throws -> [DigitalAssetID] {
        let statement = try Self.prepare("SELECT digital_asset.id FROM digital_asset JOIN track ON track.id = digital_asset.track_id JOIN disc ON disc.id = track.disc_id WHERE disc.album_id = ? ORDER BY digital_asset.id;", on: connection); defer { sqlite3_finalize(statement) }; try Self.bind(albumID.description, at: 1, to: statement); var values: [DigitalAssetID] = []
        while sqlite3_step(statement) == SQLITE_ROW { guard let raw = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: raw) else { throw DatabaseError.invalidIdentifier("digital_asset") }; values.append(.init(rawValue: uuid)) }
        return values
    }
    public func assetFingerprintCandidates() throws -> [AssetFingerprintCandidate] {
        let statement = try Self.prepare("SELECT id, storage_root_id, relative_path FROM digital_asset;", on: connection); defer { sqlite3_finalize(statement) }; var values: [AssetFingerprintCandidate] = []
        while sqlite3_step(statement) == SQLITE_ROW { guard let raw = Self.text(at: 0, from: statement), let id = UUID(uuidString: raw), let rawRoot = Self.text(at: 1, from: statement), let rootID = UUID(uuidString: rawRoot) else { throw DatabaseError.invalidIdentifier("digital_asset") }; values.append(.init(id: .init(rawValue: id), rootID: .init(rawValue: rootID), relativePath: Self.text(at: 2, from: statement) ?? "")) }; return values
    }

    public func createPlaylist(name: String) throws -> Playlist {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ValidationError.requiredField("Playlist name") }
        let id = PlaylistID(); let now = Self.milliseconds(Date())
        try transaction {
            let statement = try Self.prepare("INSERT INTO playlist (id, name, created_at, updated_at) VALUES (?, ?, ?, ?);", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(id.description, at: 1, to: statement); try Self.bind(name, at: 2, to: statement); try Self.bind(now, at: 3, to: statement); try Self.bind(now, at: 4, to: statement)
            try Self.stepDone(statement, connection: connection)
            let changes = [Self.revisionChange(entityType: "playlist", entityID: id.description, fieldName: "name", oldValue: nil, newValue: name)].compactMap { $0 }
            try incrementRevision(changes: changes)
        }
        return .init(id: id, name: name)
    }

    public func playlists() throws -> [Playlist] {
        let statement = try Self.prepare("SELECT id, name FROM playlist WHERE deleted_at IS NULL ORDER BY name COLLATE NOCASE;", on: connection); defer { sqlite3_finalize(statement) }; var values: [Playlist] = []
        while sqlite3_step(statement) == SQLITE_ROW { guard let raw = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: raw) else { throw DatabaseError.invalidIdentifier("playlist") }; values.append(.init(id: .init(rawValue: uuid), name: Self.text(at: 1, from: statement) ?? "")) }
        return values
    }

    public func deletedPlaylists() throws -> [Playlist] {
        let statement = try Self.prepare("SELECT id, name FROM playlist WHERE deleted_at IS NOT NULL ORDER BY deleted_at DESC;", on: connection); defer { sqlite3_finalize(statement) }; var values: [Playlist] = []
        while sqlite3_step(statement) == SQLITE_ROW { guard let raw = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: raw) else { throw DatabaseError.invalidIdentifier("playlist") }; values.append(.init(id: .init(rawValue: uuid), name: Self.text(at: 1, from: statement) ?? "")) }
        return values
    }

    public func renamePlaylist(_ id: PlaylistID, to name: String) throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ValidationError.requiredField("Playlist name") }
        try transaction {
            var oldName: String?
            do {
                let existing = try Self.prepare("SELECT name FROM playlist WHERE id = ? AND deleted_at IS NULL;", on: connection)
                defer { sqlite3_finalize(existing) }
                try Self.bind(id.description, at: 1, to: existing)
                guard sqlite3_step(existing) == SQLITE_ROW else { throw DatabaseError.notFound("Playlist") }
                oldName = Self.text(at: 0, from: existing)
            }
            let statement = try Self.prepare("UPDATE playlist SET name = ?, updated_at = ? WHERE id = ? AND deleted_at IS NULL;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(trimmed, at: 1, to: statement)
            try Self.bind(Self.milliseconds(Date()), at: 2, to: statement)
            try Self.bind(id.description, at: 3, to: statement)
            try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Playlist") }
            let changes = [Self.revisionChange(entityType: "playlist", entityID: id.description, fieldName: "name", oldValue: oldName, newValue: trimmed)].compactMap { $0 }
            try incrementRevision(changes: changes)
        }
    }

    public func deletePlaylist(_ id: PlaylistID) throws {
        try transaction {
            let statement = try Self.prepare("UPDATE playlist SET deleted_at = ?, updated_at = ? WHERE id = ? AND deleted_at IS NULL;", on: connection)
            defer { sqlite3_finalize(statement) }
            let now = Self.milliseconds(Date())
            try Self.bind(now, at: 1, to: statement)
            try Self.bind(now, at: 2, to: statement)
            try Self.bind(id.description, at: 3, to: statement)
            try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Playlist") }
            let changes = [Self.revisionChange(entityType: "playlist", entityID: id.description, fieldName: "status", oldValue: "active", newValue: "deleted")].compactMap { $0 }
            try incrementRevision(changes: changes)
        }
    }

    public func restorePlaylist(_ id: PlaylistID) throws {
        try transaction {
            let statement = try Self.prepare("UPDATE playlist SET deleted_at = NULL, updated_at = ? WHERE id = ? AND deleted_at IS NOT NULL;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(Self.milliseconds(Date()), at: 1, to: statement); try Self.bind(id.description, at: 2, to: statement)
            try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Deleted playlist") }
            let changes = [Self.revisionChange(entityType: "playlist", entityID: id.description, fieldName: "status", oldValue: "deleted", newValue: "active")].compactMap { $0 }
            try incrementRevision(changes: changes)
        }
    }

    public func permanentlyDeletePlaylist(_ id: PlaylistID) throws {
        try transaction {
            let statement = try Self.prepare("DELETE FROM playlist WHERE id = ? AND deleted_at IS NOT NULL;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(id.description, at: 1, to: statement); try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Deleted playlist") }
            let changes = [Self.revisionChange(entityType: "playlist", entityID: id.description, fieldName: "status", oldValue: "deleted", newValue: "permanently deleted")].compactMap { $0 }
            try incrementRevision(changes: changes)
        }
    }

    public func addTrack(_ trackID: TrackID, to playlistID: PlaylistID, itemID: UUID = UUID()) throws {
        try addTracks([PlaylistTrackAddition(id: itemID, trackID: trackID)], to: playlistID)
    }

    public func addTracks(_ additions: [PlaylistTrackAddition], to playlistID: PlaylistID) throws {
        guard !additions.isEmpty else { throw DatabaseError.invalidOperation("Choose at least one track.") }
        guard Set(additions.map(\.id)).count == additions.count else { throw DatabaseError.invalidOperation("Playlist entry identities must be distinct.") }
        try transaction {
            guard try Self.exists("SELECT 1 FROM playlist WHERE id = ? AND deleted_at IS NULL;", value: playlistID.description, on: connection) else { throw DatabaseError.notFound("Playlist") }
            var saved = 0
            for addition in additions {
                guard try Self.exists("SELECT 1 FROM track t JOIN disc d ON d.id = t.disc_id JOIN album a ON a.id = d.album_id WHERE t.id = ? AND a.deleted_at IS NULL;", value: addition.trackID.description, on: connection) else { throw DatabaseError.notFound("Active track") }
                let existing = try Self.prepare("SELECT playlist_id, track_id FROM playlist_item WHERE id = ?;", on: connection)
                defer { sqlite3_finalize(existing) }
                try Self.bind(addition.id.uuidString.lowercased(), at: 1, to: existing)
                let status = sqlite3_step(existing)
                if status == SQLITE_ROW {
                    guard Self.text(at: 0, from: existing) == playlistID.description,
                          Self.text(at: 1, from: existing) == addition.trackID.description else { throw DatabaseError.invalidOperation("Playlist entry identity belongs to another selection.") }
                    saved += 1
                } else if status != SQLITE_DONE {
                    throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection)))
                }
            }
            if saved == additions.count { return }
            guard saved == 0 else { throw DatabaseError.invalidOperation("Only part of this selection remains saved. Close the picker and review the playlist before adding again.") }
            var position = try Self.nextNumber("SELECT COALESCE(MAX(position), 0) + 1 FROM playlist_item WHERE playlist_id = ?;", ownerID: playlistID.description, on: connection)
            var changes: [RevisionChange] = []
            for addition in additions {
                let statement = try Self.prepare("INSERT INTO playlist_item (id, playlist_id, track_id, position) VALUES (?, ?, ?, ?);", on: connection)
                defer { sqlite3_finalize(statement) }
                try Self.bind(addition.id.uuidString.lowercased(), at: 1, to: statement); try Self.bind(playlistID.description, at: 2, to: statement); try Self.bind(addition.trackID.description, at: 3, to: statement); try Self.bind(Int64(position), at: 4, to: statement)
                try Self.stepDone(statement, connection: connection)
                changes += [
                    Self.revisionChange(entityType: "playlist_item", entityID: addition.id.uuidString.lowercased(), fieldName: "track_id", oldValue: nil, newValue: addition.trackID.description),
                    Self.revisionChange(entityType: "playlist_item", entityID: addition.id.uuidString.lowercased(), fieldName: "position", oldValue: nil, newValue: String(position))
                ].compactMap { $0 }
                if addition != additions.last {
                    let next = position.addingReportingOverflow(1)
                    guard !next.overflow else { throw DatabaseError.invalidOperation("Playlist is too large.") }
                    position = next.partialValue
                }
            }
            try incrementRevision(changes: changes)
        }
    }

    public func removePlaylistItem(_ id: UUID) throws {
        try transaction {
            let source = try Self.prepare("SELECT playlist_id, track_id, position FROM playlist_item WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(source) }
            try Self.bind(id.uuidString.lowercased(), at: 1, to: source)
            guard sqlite3_step(source) == SQLITE_ROW, let rawPlaylist = Self.text(at: 0, from: source), let playlistUUID = UUID(uuidString: rawPlaylist) else { throw DatabaseError.notFound("Playlist item") }
            let oldTrackID = Self.text(at: 1, from: source)
            let oldPosition = Self.int(at: 2, from: source).map(String.init)
            let statement = try Self.prepare("DELETE FROM playlist_item WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(id.uuidString.lowercased(), at: 1, to: statement)
            try Self.stepDone(statement, connection: connection)
            try renumberPlaylistItems(.init(rawValue: playlistUUID), orderedItemIDs: try playlistItemIDs(.init(rawValue: playlistUUID)))
            let changes = [
                Self.revisionChange(entityType: "playlist_item", entityID: id.uuidString.lowercased(), fieldName: "track_id", oldValue: oldTrackID, newValue: nil),
                Self.revisionChange(entityType: "playlist_item", entityID: id.uuidString.lowercased(), fieldName: "position", oldValue: oldPosition, newValue: nil)
            ].compactMap { $0 }
            try incrementRevision(changes: changes)
        }
    }

    public func movePlaylistItem(_ id: UUID, to position: Int) throws {
        try transaction {
            let source = try Self.prepare("SELECT playlist_id, position FROM playlist_item WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(source) }
            try Self.bind(id.uuidString.lowercased(), at: 1, to: source)
            guard sqlite3_step(source) == SQLITE_ROW, let rawPlaylist = Self.text(at: 0, from: source), let playlistUUID = UUID(uuidString: rawPlaylist) else { throw DatabaseError.notFound("Playlist item") }
            let oldPosition = Self.int(at: 1, from: source) ?? 0
            let playlistID = PlaylistID(rawValue: playlistUUID)
            var ids = try playlistItemIDs(playlistID)
            guard let currentIndex = ids.firstIndex(of: id) else { throw DatabaseError.notFound("Playlist item") }
            ids.remove(at: currentIndex)
            let newPosition = min(max(0, position - 1), ids.count) + 1
            ids.insert(id, at: newPosition - 1)
            try renumberPlaylistItems(playlistID, orderedItemIDs: ids)
            let changes = [Self.revisionChange(entityType: "playlist_item", entityID: id.uuidString.lowercased(), fieldName: "position", oldValue: String(oldPosition), newValue: String(newPosition))].compactMap { $0 }
            try incrementRevision(changes: changes)
        }
    }

    /// Swap displayed neighbors, validating identity/order in the same write transaction.
    public func movePlaylistItem(_ id: UUID, in playlistID: PlaylistID, adjacentTo neighborID: UUID, expectedItemIDs: [UUID]) throws {
        try transaction {
            guard try Self.exists("SELECT 1 FROM playlist WHERE id = ? AND deleted_at IS NULL;", value: playlistID.description, on: connection) else { throw DatabaseError.notFound("Active playlist") }
            let entries = try playlistItems(playlistID: playlistID)
            var ids = try playlistItemIDs(playlistID)
            guard ids == expectedItemIDs, entries.map(\.id) == ids,
                  let current = ids.firstIndex(of: id), let neighbor = ids.firstIndex(of: neighborID),
                  abs(current - neighbor) == 1 else {
                throw DatabaseError.invalidOperation("Playlist contents changed. Refresh the playlist and try again.")
            }
            ids.swapAt(current, neighbor)
            try renumberPlaylistItems(playlistID, orderedItemIDs: ids)
            let oldPositions = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0.position) })
            let changes = ids.enumerated().compactMap { index, itemID in
                Self.revisionChange(entityType: "playlist_item", entityID: itemID.uuidString.lowercased(), fieldName: "position", oldValue: oldPositions[itemID].map(String.init), newValue: String(index + 1))
            }
            try incrementRevision(changes: changes)
        }
    }

    /// Move one displayed occurrence before a target, or to the end, atomically.
    public func movePlaylistItem(_ id: UUID, in playlistID: PlaylistID, before targetID: UUID?, expectedItemIDs: [UUID]) throws {
        try transaction {
            guard try Self.exists("SELECT 1 FROM playlist WHERE id = ? AND deleted_at IS NULL;", value: playlistID.description, on: connection) else { throw DatabaseError.notFound("Active playlist") }
            let entries = try playlistItems(playlistID: playlistID)
            var ids = try playlistItemIDs(playlistID)
            guard ids == expectedItemIDs, entries.map(\.id) == ids,
                  let source = ids.firstIndex(of: id),
                  targetID.map({ ids.contains($0) }) ?? true else {
                throw DatabaseError.invalidOperation("Playlist contents changed. Refresh the playlist and try again.")
            }
            if targetID == id { return }
            ids.remove(at: source)
            let destination = targetID.flatMap { ids.firstIndex(of: $0) } ?? ids.count
            ids.insert(id, at: destination)
            guard ids != expectedItemIDs else { return }
            try renumberPlaylistItems(playlistID, orderedItemIDs: ids)
            let oldPositions = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0.position) })
            let changes = ids.enumerated().compactMap { index, itemID in
                Self.revisionChange(entityType: "playlist_item", entityID: itemID.uuidString.lowercased(), fieldName: "position", oldValue: oldPositions[itemID].map(String.init), newValue: String(index + 1))
            }
            try incrementRevision(changes: changes)
        }
    }

    public func playlistItems(playlistID: PlaylistID) throws -> [PlaylistItem] {
        let statement = try Self.prepare("SELECT playlist_item.id, playlist_item.track_id, playlist_item.position, track.title FROM playlist_item JOIN track ON track.id = playlist_item.track_id WHERE playlist_item.playlist_id = ? ORDER BY playlist_item.position;", on: connection); defer { sqlite3_finalize(statement) }; try Self.bind(playlistID.description, at: 1, to: statement); var values: [PlaylistItem] = []
        while true {
            let status = sqlite3_step(statement)
            if status == SQLITE_DONE { return values }
            guard status == SQLITE_ROW else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
            guard let raw = Self.text(at: 0, from: statement), let id = UUID(uuidString: raw), let rawTrack = Self.text(at: 1, from: statement), let trackUUID = UUID(uuidString: rawTrack) else { throw DatabaseError.invalidIdentifier("playlist_item") }
            values.append(.init(id: id, playlistID: playlistID, trackID: .init(rawValue: trackUUID), position: Int(Self.int(at: 2, from: statement) ?? 0), title: Self.text(at: 3, from: statement) ?? ""))
        }
    }

    /// Full active catalogue, independent of the Albums browser's search.
    public func trackBrowseSummaries() throws -> [TrackBrowseSummary] {
        let statement = try Self.prepare("""
            SELECT t.id, a.id, t.title, a.title, d.number, t.number, t.duration_ms, asset.id, asset.availability, root.status
            FROM track t JOIN disc d ON d.id = t.disc_id JOIN album a ON a.id = d.album_id
            LEFT JOIN digital_asset asset ON asset.id = (SELECT id FROM digital_asset WHERE track_id = t.id ORDER BY id LIMIT 1)
            LEFT JOIN storage_root root ON root.id = asset.storage_root_id
            WHERE a.deleted_at IS NULL ORDER BY a.title, a.id, d.number, t.number, t.id;
            """, on: connection)
        defer { sqlite3_finalize(statement) }
        var result = [TrackBrowseSummary]()
        while true {
            let status = sqlite3_step(statement)
            if status == SQLITE_DONE { return result }
            guard status == SQLITE_ROW else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
            guard let track = Self.text(at: 0, from: statement).flatMap(UUID.init(uuidString:)),
                  let album = Self.text(at: 1, from: statement).flatMap(UUID.init(uuidString:)) else { throw DatabaseError.invalidIdentifier("Track browse summary") }
            let audioStatus = TrackAudioStatus.derive(hasAsset: Self.text(at: 7, from: statement) != nil,
                                               asset: Self.text(at: 8, from: statement).flatMap(DigitalAssetAvailability.init(rawValue:)),
                                               root: Self.text(at: 9, from: statement).flatMap(StorageRootStatus.init(rawValue:)))
            result.append(.init(id: .init(rawValue: track), albumID: .init(rawValue: album), title: Self.text(at: 2, from: statement) ?? "", albumTitle: Self.text(at: 3, from: statement) ?? "", discNumber: Int(Self.int(at: 4, from: statement) ?? 0), trackNumber: Int(Self.int(at: 5, from: statement) ?? 0), durationMilliseconds: Self.int(at: 6, from: statement).map(Int.init), audioStatus: audioStatus))
        }
    }

    /// One active-playlist read for browsing; duplicate track entries retain their item IDs.
    public func playlistContents() throws -> [PlaylistID: [PlaylistItem]] {
        let statement = try Self.prepare("""
            SELECT p.id, i.id, i.track_id, i.position, t.title
            FROM playlist p JOIN playlist_item i ON i.playlist_id = p.id
            JOIN track t ON t.id = i.track_id WHERE p.deleted_at IS NULL
            ORDER BY p.id, i.position, i.id;
            """, on: connection)
        defer { sqlite3_finalize(statement) }
        var result = [PlaylistID: [PlaylistItem]]()
        while true {
            let status = sqlite3_step(statement)
            if status == SQLITE_DONE { return result }
            guard status == SQLITE_ROW else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
            guard let playlist = Self.text(at: 0, from: statement).flatMap(UUID.init(uuidString:)),
                  let item = Self.text(at: 1, from: statement).flatMap(UUID.init(uuidString:)),
                  let track = Self.text(at: 2, from: statement).flatMap(UUID.init(uuidString:)) else { throw DatabaseError.invalidIdentifier("Playlist contents") }
            let id = PlaylistID(rawValue: playlist)
            result[id, default: []].append(.init(id: item, playlistID: id, trackID: .init(rawValue: track), position: Int(Self.int(at: 3, from: statement) ?? 0), title: Self.text(at: 4, from: statement) ?? ""))
        }
    }

    private func playlistItemIDs(_ playlistID: PlaylistID) throws -> [UUID] {
        let statement = try Self.prepare("SELECT id FROM playlist_item WHERE playlist_id = ? ORDER BY position;", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(playlistID.description, at: 1, to: statement)
        var values: [UUID] = []
        while true {
            let status = sqlite3_step(statement)
            if status == SQLITE_DONE { return values }
            guard status == SQLITE_ROW else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
            guard let raw = Self.text(at: 0, from: statement), let id = UUID(uuidString: raw) else { throw DatabaseError.invalidIdentifier("playlist_item") }
            values.append(id)
        }
    }

    private func renumberPlaylistItems(_ playlistID: PlaylistID, orderedItemIDs: [UUID]) throws {
        let offset = try Self.prepare("UPDATE playlist_item SET position = position + 1000000 WHERE playlist_id = ?;", on: connection)
        defer { sqlite3_finalize(offset) }
        try Self.bind(playlistID.description, at: 1, to: offset)
        try Self.stepDone(offset, connection: connection)
        let update = try Self.prepare("UPDATE playlist_item SET position = ? WHERE id = ? AND playlist_id = ?;", on: connection)
        defer { sqlite3_finalize(update) }
        for (index, id) in orderedItemIDs.enumerated() {
            sqlite3_reset(update)
            try Self.bind(Int64(index + 1), at: 1, to: update)
            try Self.bind(id.uuidString.lowercased(), at: 2, to: update)
            try Self.bind(playlistID.description, at: 3, to: update)
            try Self.stepDone(update, connection: connection)
        }
    }

    public func finishImportBatch(_ batchID: ImportBatchID, status: ImportBatchStatus, errorSummary: String? = nil) throws {
        guard status != .scanning else { throw DatabaseError.invalidOperation("A finished import batch must have a terminal status.") }
        try transaction {
            let statement = try Self.prepare("UPDATE import_batch SET status = ?, completed_at = ?, error_summary = ? WHERE id = ? AND status = 'scanning';", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(status.rawValue, at: 1, to: statement); try Self.bind(Self.milliseconds(Date()), at: 2, to: statement); try Self.bind(errorSummary, at: 3, to: statement); try Self.bind(batchID.description, at: 4, to: statement); try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Active import batch") }
        }
    }

    public func recoverInterruptedImportBatches() throws {
        try transaction {
            let statement = try Self.prepare("UPDATE import_batch SET status = 'cancelled', completed_at = ?, error_summary = COALESCE(error_summary, 'Scan interrupted by a previous app session.') WHERE kind = 'scan' AND status = 'scanning';", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(Self.milliseconds(Date()), at: 1, to: statement); try Self.stepDone(statement, connection: connection)
        }
    }

    public func createLocation(_ draft: NewPhysicalLocation) throws -> PhysicalLocation {
        let valid = try draft.validated()
        let id = PhysicalLocationID()
        try transaction {
            if let parentID = valid.parentID {
                guard try Self.exists("SELECT 1 FROM physical_location WHERE id = ? LIMIT 1;", value: parentID.description, on: connection) else {
                    throw DatabaseError.notFound("Parent physical location")
                }
            }
            let statement = try Self.prepare("""
                INSERT INTO physical_location (id, parent_id, name, sort_order, notes)
                VALUES (?, ?, ?, ?, ?);
                """, on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(id.description, at: 1, to: statement)
            try Self.bind(valid.parentID?.description, at: 2, to: statement)
            try Self.bind(valid.name, at: 3, to: statement)
            try Self.bind(Int64(valid.sortOrder), at: 4, to: statement)
            try Self.bind(valid.notes, at: 5, to: statement)
            try Self.stepDone(statement, connection: connection)
            try incrementRevision()
        }
        return .init(id: id, name: valid.name, parentID: valid.parentID, sortOrder: valid.sortOrder, notes: valid.notes)
    }

    public func locations() throws -> [PhysicalLocation] {
        let statement = try Self.prepare("SELECT id, parent_id, name, sort_order, notes FROM physical_location ORDER BY sort_order, name COLLATE NOCASE;", on: connection)
        defer { sqlite3_finalize(statement) }
        var results: [PhysicalLocation] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let rawID = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: rawID) else { throw DatabaseError.invalidIdentifier("physical_location.id") }
            let parentID = Self.text(at: 1, from: statement).flatMap(UUID.init(uuidString:)).map(PhysicalLocationID.init(rawValue:))
            results.append(.init(
                id: .init(rawValue: uuid),
                name: Self.text(at: 2, from: statement) ?? "",
                parentID: parentID,
                sortOrder: Int(Self.int(at: 3, from: statement) ?? 0),
                notes: Self.text(at: 4, from: statement)
            ))
        }
        return results
    }

    public func renameLocation(_ id: PhysicalLocationID, to name: String) throws {
        let draft = try NewPhysicalLocation(name: name).validated()
        try transaction {
            let statement = try Self.prepare("UPDATE physical_location SET name = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(draft.name, at: 1, to: statement)
            try Self.bind(id.description, at: 2, to: statement)
            try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Physical location") }
            try incrementRevision()
        }
    }

    public func moveLocation(_ id: PhysicalLocationID, under parentID: PhysicalLocationID?) throws {
        try transaction {
            guard try Self.exists("SELECT 1 FROM physical_location WHERE id = ? LIMIT 1;", value: id.description, on: connection) else {
                throw DatabaseError.notFound("Physical location")
            }
            if let parentID {
                guard parentID != id else { throw DatabaseError.invalidOperation("A location cannot be moved inside itself.") }
                guard try Self.exists("SELECT 1 FROM physical_location WHERE id = ? LIMIT 1;", value: parentID.description, on: connection) else {
                    throw DatabaseError.notFound("Parent physical location")
                }
                let descendants = try Self.prepare("""
                    WITH RECURSIVE descendants(id) AS (
                        SELECT id FROM physical_location WHERE parent_id = ?
                        UNION ALL
                        SELECT child.id
                        FROM physical_location child
                        JOIN descendants parent ON child.parent_id = parent.id
                    )
                    SELECT 1 FROM descendants WHERE id = ? LIMIT 1;
                    """, on: connection)
                defer { sqlite3_finalize(descendants) }
                try Self.bind(id.description, at: 1, to: descendants)
                try Self.bind(parentID.description, at: 2, to: descendants)
                if sqlite3_step(descendants) == SQLITE_ROW {
                    throw DatabaseError.invalidOperation("A location cannot be moved inside one of its descendants.")
                }
            }
            let statement = try Self.prepare("UPDATE physical_location SET parent_id = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(parentID?.description, at: 1, to: statement)
            try Self.bind(id.description, at: 2, to: statement)
            try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Physical location") }
            try incrementRevision()
        }
    }

    public func deleteLocation(_ id: PhysicalLocationID) throws {
        try transaction {
            guard try Self.exists("SELECT 1 FROM physical_location WHERE id = ? LIMIT 1;", value: id.description, on: connection) else {
                throw DatabaseError.notFound("Physical location")
            }
            guard !(try Self.exists("SELECT 1 FROM physical_location WHERE parent_id = ? LIMIT 1;", value: id.description, on: connection)) else {
                throw DatabaseError.invalidOperation("Move or remove child locations before deleting this location.")
            }
            guard !(try Self.exists("SELECT 1 FROM album WHERE physical_location_id = ? LIMIT 1;", value: id.description, on: connection)) else {
                throw DatabaseError.invalidOperation("Move albums using this location before deleting it.")
            }
            guard !(try Self.exists("SELECT 1 FROM box_set WHERE physical_location_id = ? LIMIT 1;", value: id.description, on: connection)) else {
                throw DatabaseError.invalidOperation("Move box sets using this location before deleting it.")
            }
            let statement = try Self.prepare("DELETE FROM physical_location WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(id.description, at: 1, to: statement)
            try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Physical location") }
            try incrementRevision()
        }
    }

    public func createAlbum(_ draft: NewAlbum) throws -> Album {
        try createAlbum(draft, in: nil, at: nil)
    }

    public func createAlbum(
        _ draft: NewAlbum,
        in boxSetID: BoxSetID?,
        at position: Int? = nil,
        contributors: [NewAlbumContributorCredit] = [],
        frontArtworkPath: String? = nil,
        frontArtworkSource: String = "managed-user-selected",
        musicBrainzReleaseID: String? = nil,
        discs: [NewAlbumDisc] = []
    ) throws -> Album {
        var valid = try draft.validated()
        let validContributors = try contributors.map { try $0.validated() }
        if !discs.isEmpty {
            guard discs.count == valid.discCount,
                  discs.map(\.number).sorted() == Array(1...valid.discCount) else {
                throw DatabaseError.invalidOperation("Track-list discs must match the album disc count and have unique positions starting at 1.")
            }
            for disc in discs {
                let numbers = disc.tracks.map(\.number)
                guard !numbers.isEmpty, numbers.allSatisfy({ $0 >= 0 }), Set(numbers).count == numbers.count else {
                    throw DatabaseError.invalidOperation("Track positions must be nonnegative and unique within each disc.")
                }
                for track in disc.tracks { _ = try track.draft.validated() }
            }
        }
        let releaseID: String?
        if let musicBrainzReleaseID {
            guard musicBrainzReleaseID.count == 36, let uuid = UUID(uuidString: musicBrainzReleaseID) else { throw DatabaseError.invalidIdentifier("MusicBrainz release ID") }
            releaseID = uuid.uuidString.lowercased()
        } else { releaseID = nil }
        let validFrontArtworkPath = frontArtworkPath?.trimmingCharacters(in: .whitespacesAndNewlines)
        if frontArtworkPath != nil && validFrontArtworkPath?.isEmpty != false {
            throw DatabaseError.invalidOperation("Front artwork path cannot be blank.")
        }
        if boxSetID != nil {
            valid.hasCD = true
            valid.physicalLocationID = nil
            valid.isPhysicalLocationUnknown = false
            valid = try valid.validated()
        }
        let id = AlbumID()
        let now = Date()
        try transaction {
            let statement = try Self.prepare("""
                INSERT INTO album (
                    id, title, edition_label, release_year, country_code, label_name,
                    catalogue_number, barcode, remaster_year, media_format, disc_count,
                    has_cd, physical_location_id, physical_note, notes, rating, is_favourite,
                    physical_location_unknown, created_at, updated_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);
                """, on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(id.description, at: 1, to: statement)
            try Self.bind(valid.title, at: 2, to: statement)
            try Self.bind(valid.editionLabel, at: 3, to: statement)
            try Self.bind(valid.releaseYear.map(Int64.init), at: 4, to: statement)
            try Self.bind(valid.countryCode, at: 5, to: statement)
            try Self.bind(valid.labelName, at: 6, to: statement)
            try Self.bind(valid.catalogueNumber, at: 7, to: statement)
            try Self.bind(valid.barcode, at: 8, to: statement)
            try Self.bind(valid.remasterYear.map(Int64.init), at: 9, to: statement)
            try Self.bind(valid.mediaFormat, at: 10, to: statement)
            try Self.bind(Int64(valid.discCount), at: 11, to: statement)
            try Self.bind(valid.hasCD ? 1 : 0, at: 12, to: statement)
            try Self.bind(valid.physicalLocationID?.description, at: 13, to: statement)
            try Self.bind(valid.physicalNote, at: 14, to: statement)
            try Self.bind(valid.notes, at: 15, to: statement)
            try Self.bind(valid.rating.map(Int64.init), at: 16, to: statement)
            try Self.bind(valid.isFavourite ? 1 : 0, at: 17, to: statement)
            try Self.bind(valid.isPhysicalLocationUnknown ? 1 : 0, at: 18, to: statement)
            try Self.bind(Self.milliseconds(now), at: 19, to: statement)
            try Self.bind(Self.milliseconds(now), at: 20, to: statement)
            try Self.stepDone(statement, connection: connection)
            if let boxSetID {
                guard try Self.exists("SELECT 1 FROM box_set WHERE id = ? AND deleted_at IS NULL;", value: boxSetID.description, on: connection) else { throw DatabaseError.notFound("Box set") }
                let membership = try Self.prepare("INSERT INTO box_set_album (box_set_id, album_id, position) VALUES (?, ?, ?);", on: connection)
                defer { sqlite3_finalize(membership) }
                try Self.bind(boxSetID.description, at: 1, to: membership)
                try Self.bind(id.description, at: 2, to: membership)
                let resolvedPosition: Int
                if let position { resolvedPosition = position }
                else { resolvedPosition = try Self.nextBoxPosition(for: boxSetID, on: connection) }
                try Self.bind(Int64(resolvedPosition), at: 3, to: membership)
                try Self.stepDone(membership, connection: connection)
            }

            var nextPositions: [ContributorRole: Int] = [:]
            for credit in validContributors {
                let contributorID: ContributorID
                let existing = try Self.prepare("SELECT id FROM contributor WHERE name = ? COLLATE NOCASE ORDER BY created_at, id LIMIT 1;", on: connection)
                defer { sqlite3_finalize(existing) }
                try Self.bind(credit.name, at: 1, to: existing)
                let lookupResult = sqlite3_step(existing)
                if lookupResult == SQLITE_ROW {
                    guard let rawID = Self.text(at: 0, from: existing), let uuid = UUID(uuidString: rawID) else {
                        throw DatabaseError.invalidIdentifier("contributor.id")
                    }
                    contributorID = ContributorID(rawValue: uuid)
                } else if lookupResult == SQLITE_DONE {
                    contributorID = ContributorID()
                    let contributor = try Self.prepare("INSERT INTO contributor (id, name, sort_name, created_at, updated_at) VALUES (?, ?, NULL, ?, ?);", on: connection)
                    defer { sqlite3_finalize(contributor) }
                    let timestamp = Self.milliseconds(now)
                    try Self.bind(contributorID.description, at: 1, to: contributor)
                    try Self.bind(credit.name, at: 2, to: contributor)
                    try Self.bind(timestamp, at: 3, to: contributor)
                    try Self.bind(timestamp, at: 4, to: contributor)
                    try Self.stepDone(contributor, connection: connection)
                } else {
                    throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection)))
                }

                let creditPosition = nextPositions[credit.role, default: 0]
                nextPositions[credit.role] = creditPosition + 1
                let statement = try Self.prepare("INSERT INTO album_contributor (album_id, contributor_id, role, credited_name, position) VALUES (?, ?, ?, ?, ?);", on: connection)
                defer { sqlite3_finalize(statement) }
                try Self.bind(id.description, at: 1, to: statement)
                try Self.bind(contributorID.description, at: 2, to: statement)
                try Self.bind(credit.role.rawValue, at: 3, to: statement)
                try Self.bind(credit.creditedName, at: 4, to: statement)
                try Self.bind(Int64(creditPosition), at: 5, to: statement)
                try Self.stepDone(statement, connection: connection)
            }

            for disc in discs {
                let discID = DiscID()
                let medium = try Self.prepare("INSERT INTO disc (id, album_id, number, title, media_format) VALUES (?, ?, ?, ?, ?);", on: connection)
                defer { sqlite3_finalize(medium) }
                try Self.bind(discID.description, at: 1, to: medium)
                try Self.bind(id.description, at: 2, to: medium)
                try Self.bind(Int64(disc.number), at: 3, to: medium)
                try Self.bind(disc.title, at: 4, to: medium)
                try Self.bind(disc.mediaFormat, at: 5, to: medium)
                try Self.stepDone(medium, connection: connection)
                for track in disc.tracks {
                    let draft = track.draft
                    let row = try Self.prepare("INSERT INTO track (id, disc_id, number, display_position, title, duration_ms, work_name, movement_number, movement_name, is_instrumental, rating) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);", on: connection)
                    defer { sqlite3_finalize(row) }
                    try Self.bind(TrackID().description, at: 1, to: row)
                    try Self.bind(discID.description, at: 2, to: row)
                    try Self.bind(Int64(track.number), at: 3, to: row)
                    try Self.bind(draft.displayPosition, at: 4, to: row)
                    try Self.bind(draft.title, at: 5, to: row)
                    try Self.bind(draft.durationMilliseconds.map(Int64.init), at: 6, to: row)
                    try Self.bind(draft.workName, at: 7, to: row)
                    try Self.bind(draft.movementNumber.map(Int64.init), at: 8, to: row)
                    try Self.bind(draft.movementName, at: 9, to: row)
                    try Self.bind(draft.isInstrumental.map { Int64($0 ? 1 : 0) }, at: 10, to: row)
                    try Self.bind(draft.rating.map(Int64.init), at: 11, to: row)
                    try Self.stepDone(row, connection: connection)
                }
            }
            if let releaseID {
                let identifier = try Self.prepare("INSERT INTO external_identifier (id, owner_type, owner_id, provider, kind, value) VALUES (?, 'album', ?, 'musicbrainz', 'release', ?);", on: connection)
                defer { sqlite3_finalize(identifier) }
                try Self.bind(UUID().uuidString.lowercased(), at: 1, to: identifier)
                try Self.bind(id.description, at: 2, to: identifier)
                try Self.bind(releaseID, at: 3, to: identifier)
                try Self.stepDone(identifier, connection: connection)
            }
            if let validFrontArtworkPath {
                let artworkID = UUID()
                let artwork = try Self.prepare("INSERT INTO artwork (id, owner_type, owner_id, role, local_path, source, is_selected) VALUES (?, 'album', ?, 'front', ?, ?, 1);", on: connection)
                defer { sqlite3_finalize(artwork) }
                try Self.bind(artworkID.uuidString.lowercased(), at: 1, to: artwork)
                try Self.bind(id.description, at: 2, to: artwork)
                try Self.bind(validFrontArtworkPath, at: 3, to: artwork)
                try Self.bind(frontArtworkSource, at: 4, to: artwork)
                try Self.stepDone(artwork, connection: connection)
            }
            try incrementRevision()
        }
        return .init(id: id, from: valid, createdAt: now, updatedAt: now)
    }

    public func album(id: AlbumID) throws -> Album? {
        let statement = try Self.prepare(Self.albumSelect + " WHERE id = ? AND deleted_at IS NULL;", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(id.description, at: 1, to: statement)
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return try Self.album(from: statement)
    }

    public func musicBrainzReleaseIDs() throws -> [AlbumID: String] {
        let statement = try Self.prepare("SELECT e.owner_id, e.value FROM external_identifier e JOIN album a ON a.id = e.owner_id WHERE e.owner_type = 'album' AND e.provider = 'musicbrainz' AND e.kind = 'release' AND a.deleted_at IS NULL ORDER BY e.id;", on: connection)
        defer { sqlite3_finalize(statement) }
        var result: [AlbumID: String] = [:]
        var status = sqlite3_step(statement)
        while status == SQLITE_ROW {
            guard let raw = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: raw), let value = Self.text(at: 1, from: statement) else { throw DatabaseError.invalidIdentifier("External album identifier") }
            result[AlbumID(rawValue: uuid)] = value
            status = sqlite3_step(statement)
        }
        guard status == SQLITE_DONE else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
        return result
    }

    public func updateAlbum(_ id: AlbumID, with draft: NewAlbum) throws -> Album {
        let valid = try draft.validated()
        try transaction {
            guard let existing = try album(id: id) else { throw DatabaseError.notFound("Album") }
            if try boxPlacement(for: id) != nil, (valid.physicalLocationID != nil || valid.isPhysicalLocationUnknown || !valid.hasCD) {
                throw DatabaseError.invalidOperation("A boxed album inherits its physical placement. Remove it from the box before changing CD location or availability.")
            }
            let changes = [
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "title", oldValue: existing.title, newValue: valid.title),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "edition_label", oldValue: existing.editionLabel, newValue: valid.editionLabel),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "release_year", oldValue: existing.releaseYear.map(String.init), newValue: valid.releaseYear.map(String.init)),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "country_code", oldValue: existing.countryCode, newValue: valid.countryCode),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "label_name", oldValue: existing.labelName, newValue: valid.labelName),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "catalogue_number", oldValue: existing.catalogueNumber, newValue: valid.catalogueNumber),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "barcode", oldValue: existing.barcode, newValue: valid.barcode),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "remaster_year", oldValue: existing.remasterYear.map(String.init), newValue: valid.remasterYear.map(String.init)),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "media_format", oldValue: existing.mediaFormat, newValue: valid.mediaFormat),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "disc_count", oldValue: String(existing.discCount), newValue: String(valid.discCount)),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "has_cd", oldValue: Self.boolValue(existing.hasCD), newValue: Self.boolValue(valid.hasCD)),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "physical_location_id", oldValue: existing.physicalLocationID?.description, newValue: valid.physicalLocationID?.description),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "physical_location_unknown", oldValue: Self.boolValue(existing.isPhysicalLocationUnknown), newValue: Self.boolValue(valid.isPhysicalLocationUnknown)),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "physical_note", oldValue: existing.physicalNote, newValue: valid.physicalNote),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "notes", oldValue: existing.notes, newValue: valid.notes),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "rating", oldValue: existing.rating.map(String.init), newValue: valid.rating.map(String.init)),
                Self.revisionChange(entityType: "album", entityID: id.description, fieldName: "is_favourite", oldValue: Self.boolValue(existing.isFavourite), newValue: Self.boolValue(valid.isFavourite))
            ].compactMap { $0 }
            let statement = try Self.prepare("""
                UPDATE album SET title = ?, edition_label = ?, release_year = ?, country_code = ?, label_name = ?,
                    catalogue_number = ?, barcode = ?, remaster_year = ?, media_format = ?, disc_count = ?, has_cd = ?,
                    physical_location_id = ?, physical_location_unknown = ?, physical_note = ?, notes = ?, rating = ?,
                    is_favourite = ?, updated_at = ? WHERE id = ? AND deleted_at IS NULL;
                """, on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(valid.title, at: 1, to: statement)
            try Self.bind(valid.editionLabel, at: 2, to: statement)
            try Self.bind(valid.releaseYear.map(Int64.init), at: 3, to: statement)
            try Self.bind(valid.countryCode, at: 4, to: statement)
            try Self.bind(valid.labelName, at: 5, to: statement)
            try Self.bind(valid.catalogueNumber, at: 6, to: statement)
            try Self.bind(valid.barcode, at: 7, to: statement)
            try Self.bind(valid.remasterYear.map(Int64.init), at: 8, to: statement)
            try Self.bind(valid.mediaFormat, at: 9, to: statement)
            try Self.bind(Int64(valid.discCount), at: 10, to: statement)
            try Self.bind(valid.hasCD ? 1 : 0, at: 11, to: statement)
            try Self.bind(valid.physicalLocationID?.description, at: 12, to: statement)
            try Self.bind(valid.isPhysicalLocationUnknown ? 1 : 0, at: 13, to: statement)
            try Self.bind(valid.physicalNote, at: 14, to: statement)
            try Self.bind(valid.notes, at: 15, to: statement)
            try Self.bind(valid.rating.map(Int64.init), at: 16, to: statement)
            try Self.bind(valid.isFavourite ? 1 : 0, at: 17, to: statement)
            try Self.bind(Self.milliseconds(Date()), at: 18, to: statement)
            try Self.bind(id.description, at: 19, to: statement)
            try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Album") }
            try incrementRevision(changes: changes)
        }
        guard let updated = try album(id: id) else { throw DatabaseError.notFound("Album") }
        return updated
    }

    public func albums(matching term: String? = nil) throws -> [Album] {
        let query: String
        if let term, !term.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            query = Self.albumSelect + " WHERE deleted_at IS NULL AND (title LIKE ? COLLATE NOCASE OR edition_label LIKE ? COLLATE NOCASE OR catalogue_number LIKE ? COLLATE NOCASE OR barcode LIKE ? COLLATE NOCASE OR EXISTS (SELECT 1 FROM album_alias WHERE album_alias.album_id = album.id AND album_alias.name LIKE ? COLLATE NOCASE) OR EXISTS (SELECT 1 FROM disc JOIN track ON track.disc_id = disc.id WHERE disc.album_id = album.id AND track.title LIKE ? COLLATE NOCASE) OR EXISTS (SELECT 1 FROM album_contributor JOIN contributor ON contributor.id = album_contributor.contributor_id WHERE album_contributor.album_id = album.id AND contributor.name LIKE ? COLLATE NOCASE) OR EXISTS (SELECT 1 FROM disc JOIN track ON track.disc_id = disc.id JOIN track_contributor ON track_contributor.track_id = track.id JOIN contributor ON contributor.id = track_contributor.contributor_id WHERE disc.album_id = album.id AND contributor.name LIKE ? COLLATE NOCASE) OR EXISTS (SELECT 1 FROM box_set_album JOIN box_set ON box_set.id = box_set_album.box_set_id WHERE box_set_album.album_id = album.id AND box_set.title LIKE ? COLLATE NOCASE) OR EXISTS (SELECT 1 FROM physical_location WHERE physical_location.id = album.physical_location_id AND physical_location.name LIKE ? COLLATE NOCASE) OR EXISTS (SELECT 1 FROM box_set_album JOIN box_set ON box_set.id = box_set_album.box_set_id JOIN physical_location ON physical_location.id = box_set.physical_location_id WHERE box_set_album.album_id = album.id AND physical_location.name LIKE ? COLLATE NOCASE) OR EXISTS (SELECT 1 FROM catalogue_search WHERE catalogue_search.owner_type = 'album' AND catalogue_search.owner_id = album.id AND catalogue_search MATCH ?)) ORDER BY title COLLATE NOCASE, edition_label COLLATE NOCASE;"
        } else {
            query = Self.albumSelect + " WHERE deleted_at IS NULL ORDER BY title COLLATE NOCASE, edition_label COLLATE NOCASE;"
        }
        let statement = try Self.prepare(query, on: connection)
        defer { sqlite3_finalize(statement) }
        if let term, !term.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let pattern = "%\(term)%"
            for index in 1...11 { try Self.bind(pattern, at: Int32(index), to: statement) }
            try Self.bind(Self.ftsQuery(for: term), at: 12, to: statement)
        }
        var rows: [Album] = []
        while sqlite3_step(statement) == SQLITE_ROW { rows.append(try Self.album(from: statement)) }
        return rows
    }

    public func createBoxSet(_ draft: NewBoxSet) throws -> BoxSet {
        let valid = try draft.validated()
        let id = BoxSetID()
        let now = Self.milliseconds(Date())
        try transaction {
            let statement = try Self.prepare("""
                INSERT INTO box_set (id, title, edition_label, physical_location_id, notes, created_at, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?);
                """, on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(id.description, at: 1, to: statement)
            try Self.bind(valid.title, at: 2, to: statement)
            try Self.bind(valid.editionLabel, at: 3, to: statement)
            try Self.bind(valid.physicalLocationID.description, at: 4, to: statement)
            try Self.bind(valid.notes, at: 5, to: statement)
            try Self.bind(now, at: 6, to: statement)
            try Self.bind(now, at: 7, to: statement)
            try Self.stepDone(statement, connection: connection)
            try incrementRevision()
        }
        return .init(id: id, title: valid.title, editionLabel: valid.editionLabel, physicalLocationID: valid.physicalLocationID)
    }

    public func boxSets() throws -> [BoxSet] {
        let statement = try Self.prepare("SELECT id, title, edition_label, physical_location_id FROM box_set WHERE deleted_at IS NULL ORDER BY title COLLATE NOCASE, edition_label COLLATE NOCASE;", on: connection)
        defer { sqlite3_finalize(statement) }
        var results: [BoxSet] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard
                let rawID = Self.text(at: 0, from: statement), let id = UUID(uuidString: rawID),
                let rawLocationID = Self.text(at: 3, from: statement), let locationID = UUID(uuidString: rawLocationID)
            else { throw DatabaseError.invalidIdentifier("box_set") }
            results.append(.init(id: .init(rawValue: id), title: Self.text(at: 1, from: statement) ?? "", editionLabel: Self.text(at: 2, from: statement), physicalLocationID: .init(rawValue: locationID)))
        }
        return results
    }

    public func deletedBoxSets() throws -> [BoxSet] {
        let statement = try Self.prepare("SELECT id, title, edition_label, physical_location_id FROM box_set WHERE deleted_at IS NOT NULL ORDER BY deleted_at DESC;", on: connection)
        defer { sqlite3_finalize(statement) }
        var results: [BoxSet] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let rawID = Self.text(at: 0, from: statement), let id = UUID(uuidString: rawID), let rawLocationID = Self.text(at: 3, from: statement), let locationID = UUID(uuidString: rawLocationID) else { throw DatabaseError.invalidIdentifier("box_set") }
            results.append(.init(id: .init(rawValue: id), title: Self.text(at: 1, from: statement) ?? "", editionLabel: Self.text(at: 2, from: statement), physicalLocationID: .init(rawValue: locationID)))
        }
        return results
    }

    public func softDeleteEmptyBoxSet(_ id: BoxSetID) throws {
        try transaction {
            guard try Self.exists("SELECT 1 FROM box_set WHERE id = ? AND deleted_at IS NULL;", value: id.description, on: connection) else { throw DatabaseError.notFound("Box set") }
            guard !(try Self.exists("SELECT 1 FROM box_set_album WHERE box_set_id = ?;", value: id.description, on: connection)) else { throw DatabaseError.invalidOperation("Remove or relocate every album before moving a box set to Recently Deleted.") }
            let statement = try Self.prepare("UPDATE box_set SET deleted_at = ?, updated_at = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }
            let now = Self.milliseconds(Date()); try Self.bind(now, at: 1, to: statement); try Self.bind(now, at: 2, to: statement); try Self.bind(id.description, at: 3, to: statement)
            try Self.stepDone(statement, connection: connection); try incrementRevision()
        }
    }

    public func restoreBoxSet(_ id: BoxSetID) throws {
        try transaction {
            let statement = try Self.prepare("UPDATE box_set SET deleted_at = NULL, updated_at = ? WHERE id = ? AND deleted_at IS NOT NULL;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(Self.milliseconds(Date()), at: 1, to: statement); try Self.bind(id.description, at: 2, to: statement)
            try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Deleted box set") }
            try incrementRevision()
        }
    }

    public func boxMembers(of boxSetID: BoxSetID) throws -> [BoxSetMembership] {
        let sql = Self.albumSelect + " JOIN box_set_album ON box_set_album.album_id = album.id WHERE box_set_album.box_set_id = ? AND album.deleted_at IS NULL ORDER BY box_set_album.position;"
        let statement = try Self.prepare(sql, on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(boxSetID.description, at: 1, to: statement)
        var members: [BoxSetMembership] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            let album = try Self.album(from: statement)
            members.append(.init(album: album, boxSetID: boxSetID, position: try Self.boxPosition(for: boxSetID, albumID: album.id, on: connection)))
        }
        return members
    }

    public func boxPlacement(for albumID: AlbumID) throws -> AlbumBoxPlacement? {
        let statement = try Self.prepare("""
            SELECT box_set.id, box_set.title, box_set_album.position
            FROM box_set_album JOIN box_set ON box_set.id = box_set_album.box_set_id
            WHERE box_set_album.album_id = ? AND box_set.deleted_at IS NULL;
            """, on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(albumID.description, at: 1, to: statement)
        guard sqlite3_step(statement) == SQLITE_ROW,
              let rawID = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: rawID) else { return nil }
        return .init(boxSetID: .init(rawValue: uuid), boxSetTitle: Self.text(at: 1, from: statement) ?? "", position: Int(Self.int(at: 2, from: statement) ?? 0))
    }

    public func createDisc(albumID: AlbumID, title: String? = nil, mediaFormat: String? = nil) throws -> Disc {
        let id = DiscID(); var number = 0
        try transaction {
            guard try Self.exists("SELECT 1 FROM album WHERE id = ? AND deleted_at IS NULL;", value: albumID.description, on: connection) else { throw DatabaseError.notFound("Album") }
            number = try Self.nextNumber("SELECT COALESCE(MAX(number), 0) + 1 FROM disc WHERE album_id = ?;", ownerID: albumID.description, on: connection)
            let statement = try Self.prepare("INSERT INTO disc (id, album_id, number, title, media_format) VALUES (?, ?, ?, ?, ?);", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(id.description, at: 1, to: statement); try Self.bind(albumID.description, at: 2, to: statement); try Self.bind(Int64(number), at: 3, to: statement); try Self.bind(title, at: 4, to: statement); try Self.bind(mediaFormat, at: 5, to: statement)
            try Self.stepDone(statement, connection: connection); try incrementRevision()
        }
        return .init(id: id, albumID: albumID, number: number, title: title, mediaFormat: mediaFormat)
    }

    public func discs(albumID: AlbumID) throws -> [Disc] {
        let statement = try Self.prepare("SELECT id, number, title, media_format FROM disc WHERE album_id = ? ORDER BY number;", on: connection)
        defer { sqlite3_finalize(statement) }; try Self.bind(albumID.description, at: 1, to: statement)
        var values: [Disc] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let raw = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: raw) else { throw DatabaseError.invalidIdentifier("disc.id") }
            values.append(.init(id: .init(rawValue: uuid), albumID: albumID, number: Int(Self.int(at: 1, from: statement) ?? 0), title: Self.text(at: 2, from: statement), mediaFormat: Self.text(at: 3, from: statement)))
        }
        return values
    }

    public func reorderDisc(_ discID: DiscID, in albumID: AlbumID, to targetNumber: Int) throws {
        try transaction {
            let existing = try Self.prepare("SELECT number FROM disc WHERE id = ? AND album_id = ?;", on: connection)
            defer { sqlite3_finalize(existing) }
            try Self.bind(discID.description, at: 1, to: existing)
            try Self.bind(albumID.description, at: 2, to: existing)
            guard sqlite3_step(existing) == SQLITE_ROW else { throw DatabaseError.notFound("Disc") }
            let currentNumber = Int(Self.int(at: 0, from: existing) ?? 0)
            let count = try Self.nextNumber("SELECT COALESCE(MAX(number), 0) FROM disc WHERE album_id = ?;", ownerID: albumID.description, on: connection)
            guard (1...count).contains(targetNumber) else { throw DatabaseError.invalidOperation("Disc position is outside this album.") }
            guard targetNumber != currentNumber else { return }

            let park = try Self.prepare("UPDATE disc SET number = -1 WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(park) }
            try Self.bind(discID.description, at: 1, to: park)
            try Self.stepDone(park, connection: connection)
            let offset: Int64 = 1_000_000
            let offsetOthers = try Self.prepare("UPDATE disc SET number = number + ? WHERE album_id = ? AND id != ?;", on: connection)
            defer { sqlite3_finalize(offsetOthers) }
            try Self.bind(offset, at: 1, to: offsetOthers); try Self.bind(albumID.description, at: 2, to: offsetOthers); try Self.bind(discID.description, at: 3, to: offsetOthers)
            try Self.stepDone(offsetOthers, connection: connection)
            if targetNumber < currentNumber {
                let shift = try Self.prepare("UPDATE disc SET number = CASE WHEN number >= ? AND number < ? THEN number - ? ELSE number - ? END WHERE album_id = ?;", on: connection)
                defer { sqlite3_finalize(shift) }
                try Self.bind(offset + Int64(targetNumber), at: 1, to: shift); try Self.bind(offset + Int64(currentNumber), at: 2, to: shift); try Self.bind(offset - 1, at: 3, to: shift); try Self.bind(offset, at: 4, to: shift); try Self.bind(albumID.description, at: 5, to: shift)
                try Self.stepDone(shift, connection: connection)
            } else {
                let shift = try Self.prepare("UPDATE disc SET number = CASE WHEN number > ? AND number <= ? THEN number - ? ELSE number - ? END WHERE album_id = ?;", on: connection)
                defer { sqlite3_finalize(shift) }
                try Self.bind(offset + Int64(currentNumber), at: 1, to: shift); try Self.bind(offset + Int64(targetNumber), at: 2, to: shift); try Self.bind(offset + 1, at: 3, to: shift); try Self.bind(offset, at: 4, to: shift); try Self.bind(albumID.description, at: 5, to: shift)
                try Self.stepDone(shift, connection: connection)
            }
            let place = try Self.prepare("UPDATE disc SET number = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(place) }
            try Self.bind(Int64(targetNumber), at: 1, to: place); try Self.bind(discID.description, at: 2, to: place)
            try Self.stepDone(place, connection: connection)
            try incrementRevision()
        }
    }

    public func deleteDisc(_ discID: DiscID) throws {
        try transaction {
            let existing = try Self.prepare("SELECT album_id, number FROM disc WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(existing) }
            try Self.bind(discID.description, at: 1, to: existing)
            guard sqlite3_step(existing) == SQLITE_ROW, let albumID = Self.text(at: 0, from: existing) else { throw DatabaseError.notFound("Disc") }
            let number = Self.int(at: 1, from: existing) ?? 0
            let deletePlaylistItems = try Self.prepare("DELETE FROM playlist_item WHERE track_id IN (SELECT id FROM track WHERE disc_id = ?);", on: connection)
            defer { sqlite3_finalize(deletePlaylistItems) }
            try Self.bind(discID.description, at: 1, to: deletePlaylistItems)
            try Self.stepDone(deletePlaylistItems, connection: connection)
            let deleteAssets = try Self.prepare("DELETE FROM digital_asset WHERE track_id IN (SELECT id FROM track WHERE disc_id = ?);", on: connection)
            defer { sqlite3_finalize(deleteAssets) }
            try Self.bind(discID.description, at: 1, to: deleteAssets)
            try Self.stepDone(deleteAssets, connection: connection)
            let delete = try Self.prepare("DELETE FROM disc WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(delete) }
            try Self.bind(discID.description, at: 1, to: delete)
            try Self.stepDone(delete, connection: connection)
            try Self.closeDiscNumberGap(albumID: albumID, after: number, on: connection)
            try incrementRevision()
        }
    }

    public func createTrack(discID: DiscID, draft: NewTrack) throws -> Track {
        let valid = try draft.validated(); let id = TrackID(); var number = 0
        try transaction {
            guard try Self.exists("SELECT 1 FROM disc WHERE id = ?;", value: discID.description, on: connection) else { throw DatabaseError.notFound("Disc") }
            number = try Self.nextNumber("SELECT COALESCE(MAX(number), 0) + 1 FROM track WHERE disc_id = ?;", ownerID: discID.description, on: connection)
            let statement = try Self.prepare("INSERT INTO track (id, disc_id, number, display_position, title, duration_ms, work_name, movement_number, movement_name, is_instrumental, rating) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(id.description, at: 1, to: statement); try Self.bind(discID.description, at: 2, to: statement); try Self.bind(Int64(number), at: 3, to: statement); try Self.bind(valid.displayPosition, at: 4, to: statement); try Self.bind(valid.title, at: 5, to: statement); try Self.bind(valid.durationMilliseconds.map(Int64.init), at: 6, to: statement); try Self.bind(valid.workName, at: 7, to: statement); try Self.bind(valid.movementNumber.map(Int64.init), at: 8, to: statement); try Self.bind(valid.movementName, at: 9, to: statement); try Self.bind(valid.isInstrumental.map { Int64($0 ? 1 : 0) }, at: 10, to: statement); try Self.bind(valid.rating.map(Int64.init), at: 11, to: statement)
            try Self.stepDone(statement, connection: connection); try incrementRevision()
        }
        return .init(id: id, discID: discID, number: number, title: valid.title, displayPosition: valid.displayPosition, durationMilliseconds: valid.durationMilliseconds, workName: valid.workName, movementNumber: valid.movementNumber, movementName: valid.movementName, isInstrumental: valid.isInstrumental, rating: valid.rating)
    }

    public func updateTrack(_ trackID: TrackID, with draft: NewTrack) throws -> Track {
        let valid = try draft.validated()
        var result: Track?
        try transaction {
            let existing = try Self.prepare("SELECT disc_id, number, title, display_position, duration_ms, work_name, movement_number, movement_name, is_instrumental, rating FROM track WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(existing) }
            try Self.bind(trackID.description, at: 1, to: existing)
            guard sqlite3_step(existing) == SQLITE_ROW,
                  let rawDiscID = Self.text(at: 0, from: existing),
                  let discUUID = UUID(uuidString: rawDiscID) else { throw DatabaseError.notFound("Track") }
            let existingTrack = Track(
                id: trackID,
                discID: .init(rawValue: discUUID),
                number: Int(Self.int(at: 1, from: existing) ?? 0),
                title: Self.text(at: 2, from: existing) ?? "",
                displayPosition: Self.text(at: 3, from: existing),
                durationMilliseconds: Self.int(at: 4, from: existing).map(Int.init),
                workName: Self.text(at: 5, from: existing),
                movementNumber: Self.int(at: 6, from: existing).map(Int.init),
                movementName: Self.text(at: 7, from: existing),
                isInstrumental: Self.int(at: 8, from: existing).map { $0 == 1 },
                rating: Self.int(at: 9, from: existing).map(Int.init)
            )
            let changes = [
                Self.revisionChange(entityType: "track", entityID: trackID.description, fieldName: "title", oldValue: existingTrack.title, newValue: valid.title),
                Self.revisionChange(entityType: "track", entityID: trackID.description, fieldName: "display_position", oldValue: existingTrack.displayPosition, newValue: valid.displayPosition),
                Self.revisionChange(entityType: "track", entityID: trackID.description, fieldName: "duration_ms", oldValue: existingTrack.durationMilliseconds.map(String.init), newValue: valid.durationMilliseconds.map(String.init)),
                Self.revisionChange(entityType: "track", entityID: trackID.description, fieldName: "work_name", oldValue: existingTrack.workName, newValue: valid.workName),
                Self.revisionChange(entityType: "track", entityID: trackID.description, fieldName: "movement_number", oldValue: existingTrack.movementNumber.map(String.init), newValue: valid.movementNumber.map(String.init)),
                Self.revisionChange(entityType: "track", entityID: trackID.description, fieldName: "movement_name", oldValue: existingTrack.movementName, newValue: valid.movementName),
                Self.revisionChange(entityType: "track", entityID: trackID.description, fieldName: "is_instrumental", oldValue: Self.boolValue(existingTrack.isInstrumental), newValue: Self.boolValue(valid.isInstrumental)),
                Self.revisionChange(entityType: "track", entityID: trackID.description, fieldName: "rating", oldValue: existingTrack.rating.map(String.init), newValue: valid.rating.map(String.init))
            ].compactMap { $0 }
            let statement = try Self.prepare("UPDATE track SET title = ?, display_position = ?, duration_ms = ?, work_name = ?, movement_number = ?, movement_name = ?, is_instrumental = ?, rating = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(valid.title, at: 1, to: statement); try Self.bind(valid.displayPosition, at: 2, to: statement); try Self.bind(valid.durationMilliseconds.map(Int64.init), at: 3, to: statement); try Self.bind(valid.workName, at: 4, to: statement); try Self.bind(valid.movementNumber.map(Int64.init), at: 5, to: statement); try Self.bind(valid.movementName, at: 6, to: statement); try Self.bind(valid.isInstrumental.map { Int64($0 ? 1 : 0) }, at: 7, to: statement); try Self.bind(valid.rating.map(Int64.init), at: 8, to: statement); try Self.bind(trackID.description, at: 9, to: statement); try Self.stepDone(statement, connection: connection)
            result = .init(id: trackID, discID: existingTrack.discID, number: existingTrack.number, title: valid.title, displayPosition: valid.displayPosition, durationMilliseconds: valid.durationMilliseconds, workName: valid.workName, movementNumber: valid.movementNumber, movementName: valid.movementName, isInstrumental: valid.isInstrumental, rating: valid.rating)
            try incrementRevision(changes: changes)
        }
        guard let result else { throw DatabaseError.notFound("Track") }
        return result
    }

    public func deleteTrack(_ trackID: TrackID) throws {
        try transaction {
            let existing = try Self.prepare("SELECT disc_id, number FROM track WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(existing) }
            try Self.bind(trackID.description, at: 1, to: existing)
            guard sqlite3_step(existing) == SQLITE_ROW, let discID = Self.text(at: 0, from: existing) else { throw DatabaseError.notFound("Track") }
            let number = Self.int(at: 1, from: existing) ?? 0
            let deletePlaylistItems = try Self.prepare("DELETE FROM playlist_item WHERE track_id = ?;", on: connection)
            defer { sqlite3_finalize(deletePlaylistItems) }
            try Self.bind(trackID.description, at: 1, to: deletePlaylistItems)
            try Self.stepDone(deletePlaylistItems, connection: connection)
            let deleteAssets = try Self.prepare("DELETE FROM digital_asset WHERE track_id = ?;", on: connection)
            defer { sqlite3_finalize(deleteAssets) }
            try Self.bind(trackID.description, at: 1, to: deleteAssets)
            try Self.stepDone(deleteAssets, connection: connection)
            let delete = try Self.prepare("DELETE FROM track WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(delete) }; try Self.bind(trackID.description, at: 1, to: delete); try Self.stepDone(delete, connection: connection)
            try Self.closeTrackNumberGap(discID: discID, after: number, on: connection)
            try incrementRevision()
        }
    }

    public func track(id: TrackID) throws -> Track? {
        let statement = try Self.prepare("""
            SELECT track.disc_id, track.number, track.title, track.display_position, track.duration_ms,
                   track.work_name, track.movement_number, track.movement_name, track.is_instrumental, track.rating
            FROM track JOIN disc ON disc.id = track.disc_id JOIN album ON album.id = disc.album_id
            WHERE track.id = ? AND album.deleted_at IS NULL;
            """, on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(id.description, at: 1, to: statement)
        let result = sqlite3_step(statement)
        guard result != SQLITE_DONE else { return nil }
        guard result == SQLITE_ROW else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
        guard let rawDisc = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: rawDisc) else { throw DatabaseError.invalidIdentifier("Track disc") }
        return .init(id: id, discID: .init(rawValue: uuid), number: Int(Self.int(at: 1, from: statement) ?? 0),
                     title: Self.text(at: 2, from: statement) ?? "", displayPosition: Self.text(at: 3, from: statement),
                     durationMilliseconds: Self.int(at: 4, from: statement).map(Int.init), workName: Self.text(at: 5, from: statement),
                     movementNumber: Self.int(at: 6, from: statement).map(Int.init), movementName: Self.text(at: 7, from: statement),
                     isInstrumental: Self.int(at: 8, from: statement).map { $0 == 1 }, rating: Self.int(at: 9, from: statement).map(Int.init))
    }

    public func tracks(discID: DiscID) throws -> [Track] {
        let statement = try Self.prepare("SELECT id, number, title, display_position, duration_ms, work_name, movement_number, movement_name, is_instrumental, rating FROM track WHERE disc_id = ? ORDER BY number;", on: connection)
        defer { sqlite3_finalize(statement) }; try Self.bind(discID.description, at: 1, to: statement)
        var values: [Track] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let raw = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: raw) else { throw DatabaseError.invalidIdentifier("track.id") }
            let instrumental = Self.int(at: 8, from: statement).map { $0 == 1 }
            values.append(.init(id: .init(rawValue: uuid), discID: discID, number: Int(Self.int(at: 1, from: statement) ?? 0), title: Self.text(at: 2, from: statement) ?? "", displayPosition: Self.text(at: 3, from: statement), durationMilliseconds: Self.int(at: 4, from: statement).map(Int.init), workName: Self.text(at: 5, from: statement), movementNumber: Self.int(at: 6, from: statement).map(Int.init), movementName: Self.text(at: 7, from: statement), isInstrumental: instrumental, rating: Self.int(at: 9, from: statement).map(Int.init)))
        }
        return values
    }

    public func createContributor(_ draft: NewContributor) throws -> Contributor {
        let valid = try draft.validated(); let id = ContributorID(); let now = Self.milliseconds(Date())
        try transaction {
            let statement = try Self.prepare("INSERT INTO contributor (id, name, sort_name, created_at, updated_at) VALUES (?, ?, ?, ?, ?);", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(id.description, at: 1, to: statement); try Self.bind(valid.name, at: 2, to: statement); try Self.bind(valid.sortName, at: 3, to: statement); try Self.bind(now, at: 4, to: statement); try Self.bind(now, at: 5, to: statement); try Self.stepDone(statement, connection: connection); try incrementRevision()
        }
        return .init(id: id, name: valid.name, sortName: valid.sortName)
    }

    public func contributors() throws -> [Contributor] {
        let statement = try Self.prepare("SELECT id, name, sort_name FROM contributor ORDER BY COALESCE(sort_name, name) COLLATE NOCASE, name COLLATE NOCASE;", on: connection)
        defer { sqlite3_finalize(statement) }
        var values: [Contributor] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let raw = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: raw) else { throw DatabaseError.invalidIdentifier("contributor") }
            values.append(.init(id: .init(rawValue: uuid), name: Self.text(at: 1, from: statement) ?? "", sortName: Self.text(at: 2, from: statement)))
        }
        return values
    }

    public func albums(creditedTo contributorID: ContributorID) throws -> [Album] {
        let sql = Self.albumSelect + " WHERE deleted_at IS NULL AND (EXISTS (SELECT 1 FROM album_contributor WHERE album_contributor.album_id = album.id AND album_contributor.contributor_id = ?) OR EXISTS (SELECT 1 FROM disc JOIN track ON track.disc_id = disc.id JOIN track_contributor ON track_contributor.track_id = track.id WHERE disc.album_id = album.id AND track_contributor.contributor_id = ?)) ORDER BY title COLLATE NOCASE, edition_label COLLATE NOCASE;"
        let statement = try Self.prepare(sql, on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(contributorID.description, at: 1, to: statement); try Self.bind(contributorID.description, at: 2, to: statement)
        var values: [Album] = []
        while sqlite3_step(statement) == SQLITE_ROW { values.append(try Self.album(from: statement)) }
        return values
    }

    public func updateContributor(_ contributorID: ContributorID, with draft: NewContributor) throws -> Contributor {
        let valid = try draft.validated()
        try transaction {
            let statement = try Self.prepare("UPDATE contributor SET name = ?, sort_name = ?, updated_at = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(valid.name, at: 1, to: statement)
            try Self.bind(valid.sortName, at: 2, to: statement)
            try Self.bind(Self.milliseconds(Date()), at: 3, to: statement)
            try Self.bind(contributorID.description, at: 4, to: statement)
            try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Contributor") }
            try incrementRevision()
        }
        return .init(id: contributorID, name: valid.name, sortName: valid.sortName)
    }

    public func addAlbumContributor(_ contributorID: ContributorID, to albumID: AlbumID, role: ContributorRole, creditedName: String? = nil) throws {
        try transaction {
            guard try Self.exists("SELECT 1 FROM album WHERE id = ? AND deleted_at IS NULL;", value: albumID.description, on: connection) else { throw DatabaseError.notFound("Album") }
            guard try Self.exists("SELECT 1 FROM contributor WHERE id = ?;", value: contributorID.description, on: connection) else { throw DatabaseError.notFound("Contributor") }
            let position = try Self.nextNumber("SELECT COALESCE(MAX(position), -1) + 1 FROM album_contributor WHERE album_id = ? AND role = ?;", ownerID: albumID.description, on: connection, additionalValue: role.rawValue)
            let statement = try Self.prepare("INSERT INTO album_contributor (album_id, contributor_id, role, credited_name, position) VALUES (?, ?, ?, ?, ?);", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(albumID.description, at: 1, to: statement); try Self.bind(contributorID.description, at: 2, to: statement); try Self.bind(role.rawValue, at: 3, to: statement); try Self.bind(creditedName, at: 4, to: statement); try Self.bind(Int64(position), at: 5, to: statement); try Self.stepDone(statement, connection: connection); try incrementRevision()
        }
    }

    public func albumContributors(albumID: AlbumID) throws -> [ContributorCredit] {
        let statement = try Self.prepare("SELECT contributor.id, contributor.name, contributor.sort_name, album_contributor.role, album_contributor.credited_name, album_contributor.position FROM album_contributor JOIN contributor ON contributor.id = album_contributor.contributor_id WHERE album_contributor.album_id = ? ORDER BY album_contributor.role, album_contributor.position;", on: connection)
        defer { sqlite3_finalize(statement) }; try Self.bind(albumID.description, at: 1, to: statement)
        var values: [ContributorCredit] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let raw = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: raw), let roleRaw = Self.text(at: 3, from: statement), let role = ContributorRole(rawValue: roleRaw) else { throw DatabaseError.invalidIdentifier("album_contributor") }
            values.append(.init(contributor: .init(id: .init(rawValue: uuid), name: Self.text(at: 1, from: statement) ?? "", sortName: Self.text(at: 2, from: statement)), role: role, creditedName: Self.text(at: 4, from: statement), position: Int(Self.int(at: 5, from: statement) ?? 0)))
        }
        return values
    }

    public func deleteAlbumContributor(_ contributorID: ContributorID, from albumID: AlbumID, role: ContributorRole, position: Int) throws {
        try transaction {
            let statement = try Self.prepare("DELETE FROM album_contributor WHERE album_id = ? AND contributor_id = ? AND role = ? AND position = ?;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(albumID.description, at: 1, to: statement)
            try Self.bind(contributorID.description, at: 2, to: statement)
            try Self.bind(role.rawValue, at: 3, to: statement)
            try Self.bind(Int64(position), at: 4, to: statement)
            try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Album contributor credit") }
            try incrementRevision()
        }
    }

    public func updateAlbumContributorCredit(_ contributorID: ContributorID, in albumID: AlbumID, role: ContributorRole, position: Int, creditedName: String?, newRole: ContributorRole? = nil) throws {
        try transaction {
            let targetRole = newRole ?? role
            if targetRole == role {
                let statement = try Self.prepare("UPDATE album_contributor SET credited_name = ? WHERE album_id = ? AND contributor_id = ? AND role = ? AND position = ?;", on: connection)
                defer { sqlite3_finalize(statement) }
                try Self.bind(creditedName, at: 1, to: statement); try Self.bind(albumID.description, at: 2, to: statement); try Self.bind(contributorID.description, at: 3, to: statement); try Self.bind(role.rawValue, at: 4, to: statement); try Self.bind(Int64(position), at: 5, to: statement)
                try Self.stepDone(statement, connection: connection)
                guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Album contributor credit") }
            } else {
                let delete = try Self.prepare("DELETE FROM album_contributor WHERE album_id = ? AND contributor_id = ? AND role = ? AND position = ?;", on: connection)
                defer { sqlite3_finalize(delete) }
                try Self.bind(albumID.description, at: 1, to: delete); try Self.bind(contributorID.description, at: 2, to: delete); try Self.bind(role.rawValue, at: 3, to: delete); try Self.bind(Int64(position), at: 4, to: delete)
                try Self.stepDone(delete, connection: connection)
                guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Album contributor credit") }
                let targetPosition = try Self.nextNumber("SELECT COALESCE(MAX(position), -1) + 1 FROM album_contributor WHERE album_id = ? AND role = ?;", ownerID: albumID.description, on: connection, additionalValue: targetRole.rawValue)
                let insert = try Self.prepare("INSERT INTO album_contributor (album_id, contributor_id, role, credited_name, position) VALUES (?, ?, ?, ?, ?);", on: connection)
                defer { sqlite3_finalize(insert) }
                try Self.bind(albumID.description, at: 1, to: insert); try Self.bind(contributorID.description, at: 2, to: insert); try Self.bind(targetRole.rawValue, at: 3, to: insert); try Self.bind(creditedName, at: 4, to: insert); try Self.bind(Int64(targetPosition), at: 5, to: insert)
                try Self.stepDone(insert, connection: connection)
            }
            try incrementRevision()
        }
    }

    public func addTrackContributor(_ contributorID: ContributorID, to trackID: TrackID, role: ContributorRole, creditedName: String? = nil) throws {
        try transaction {
            guard try Self.exists("SELECT 1 FROM track WHERE id = ?;", value: trackID.description, on: connection) else { throw DatabaseError.notFound("Track") }
            guard try Self.exists("SELECT 1 FROM contributor WHERE id = ?;", value: contributorID.description, on: connection) else { throw DatabaseError.notFound("Contributor") }
            let position = try Self.nextNumber("SELECT COALESCE(MAX(position), -1) + 1 FROM track_contributor WHERE track_id = ? AND role = ?;", ownerID: trackID.description, on: connection, additionalValue: role.rawValue)
            let statement = try Self.prepare("INSERT INTO track_contributor (track_id, contributor_id, role, credited_name, position) VALUES (?, ?, ?, ?, ?);", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(trackID.description, at: 1, to: statement); try Self.bind(contributorID.description, at: 2, to: statement); try Self.bind(role.rawValue, at: 3, to: statement); try Self.bind(creditedName, at: 4, to: statement); try Self.bind(Int64(position), at: 5, to: statement); try Self.stepDone(statement, connection: connection); try incrementRevision()
        }
    }

    public func trackContributors(trackID: TrackID) throws -> [ContributorCredit] {
        let statement = try Self.prepare("SELECT contributor.id, contributor.name, contributor.sort_name, track_contributor.role, track_contributor.credited_name, track_contributor.position FROM track_contributor JOIN contributor ON contributor.id = track_contributor.contributor_id WHERE track_contributor.track_id = ? ORDER BY track_contributor.role, track_contributor.position;", on: connection)
        defer { sqlite3_finalize(statement) }; try Self.bind(trackID.description, at: 1, to: statement)
        var values: [ContributorCredit] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let raw = Self.text(at: 0, from: statement), let uuid = UUID(uuidString: raw), let roleRaw = Self.text(at: 3, from: statement), let role = ContributorRole(rawValue: roleRaw) else { throw DatabaseError.invalidIdentifier("track_contributor") }
            values.append(.init(contributor: .init(id: .init(rawValue: uuid), name: Self.text(at: 1, from: statement) ?? "", sortName: Self.text(at: 2, from: statement)), role: role, creditedName: Self.text(at: 4, from: statement), position: Int(Self.int(at: 5, from: statement) ?? 0)))
        }
        return values
    }

    public func deleteTrackContributor(_ contributorID: ContributorID, from trackID: TrackID, role: ContributorRole, position: Int) throws {
        try transaction {
            let statement = try Self.prepare("DELETE FROM track_contributor WHERE track_id = ? AND contributor_id = ? AND role = ? AND position = ?;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(trackID.description, at: 1, to: statement)
            try Self.bind(contributorID.description, at: 2, to: statement)
            try Self.bind(role.rawValue, at: 3, to: statement)
            try Self.bind(Int64(position), at: 4, to: statement)
            try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Track contributor credit") }
            try incrementRevision()
        }
    }

    public func updateTrackContributorCredit(_ contributorID: ContributorID, in trackID: TrackID, role: ContributorRole, position: Int, creditedName: String?, newRole: ContributorRole? = nil) throws {
        try transaction {
            let targetRole = newRole ?? role
            if targetRole == role {
                let statement = try Self.prepare("UPDATE track_contributor SET credited_name = ? WHERE track_id = ? AND contributor_id = ? AND role = ? AND position = ?;", on: connection)
                defer { sqlite3_finalize(statement) }
                try Self.bind(creditedName, at: 1, to: statement); try Self.bind(trackID.description, at: 2, to: statement); try Self.bind(contributorID.description, at: 3, to: statement); try Self.bind(role.rawValue, at: 4, to: statement); try Self.bind(Int64(position), at: 5, to: statement)
                try Self.stepDone(statement, connection: connection)
                guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Track contributor credit") }
            } else {
                let delete = try Self.prepare("DELETE FROM track_contributor WHERE track_id = ? AND contributor_id = ? AND role = ? AND position = ?;", on: connection)
                defer { sqlite3_finalize(delete) }
                try Self.bind(trackID.description, at: 1, to: delete); try Self.bind(contributorID.description, at: 2, to: delete); try Self.bind(role.rawValue, at: 3, to: delete); try Self.bind(Int64(position), at: 4, to: delete)
                try Self.stepDone(delete, connection: connection)
                guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Track contributor credit") }
                let targetPosition = try Self.nextNumber("SELECT COALESCE(MAX(position), -1) + 1 FROM track_contributor WHERE track_id = ? AND role = ?;", ownerID: trackID.description, on: connection, additionalValue: targetRole.rawValue)
                let insert = try Self.prepare("INSERT INTO track_contributor (track_id, contributor_id, role, credited_name, position) VALUES (?, ?, ?, ?, ?);", on: connection)
                defer { sqlite3_finalize(insert) }
                try Self.bind(trackID.description, at: 1, to: insert); try Self.bind(contributorID.description, at: 2, to: insert); try Self.bind(targetRole.rawValue, at: 3, to: insert); try Self.bind(creditedName, at: 4, to: insert); try Self.bind(Int64(targetPosition), at: 5, to: insert)
                try Self.stepDone(insert, connection: connection)
            }
            try incrementRevision()
        }
    }

    public func addAlbumArtwork(albumID: AlbumID, localPath: String, role: ArtworkRole = .front, source: String = "user-selected") throws -> Artwork {
        let id = UUID()
        try transaction {
            guard try Self.exists("SELECT 1 FROM album WHERE id = ? AND deleted_at IS NULL;", value: albumID.description, on: connection) else { throw DatabaseError.notFound("Album") }
            if role == .front {
                let deselect = try Self.prepare("UPDATE artwork SET is_selected = 0 WHERE owner_type = 'album' AND owner_id = ? AND role = 'front';", on: connection)
                defer { sqlite3_finalize(deselect) }; try Self.bind(albumID.description, at: 1, to: deselect); try Self.stepDone(deselect, connection: connection)
            }
            let statement = try Self.prepare("INSERT INTO artwork (id, owner_type, owner_id, role, local_path, source, is_selected) VALUES (?, 'album', ?, ?, ?, ?, ?);", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(id.uuidString.lowercased(), at: 1, to: statement); try Self.bind(albumID.description, at: 2, to: statement); try Self.bind(role.rawValue, at: 3, to: statement); try Self.bind(localPath, at: 4, to: statement); try Self.bind(source, at: 5, to: statement); try Self.bind(role == .front ? 1 : 0, at: 6, to: statement); try Self.stepDone(statement, connection: connection)
            let changes = [
                Self.revisionChange(entityType: "artwork", entityID: id.uuidString.lowercased(), fieldName: "local_path", oldValue: nil, newValue: localPath),
                Self.revisionChange(entityType: "artwork", entityID: id.uuidString.lowercased(), fieldName: "source", oldValue: nil, newValue: source),
                Self.revisionChange(entityType: "artwork", entityID: id.uuidString.lowercased(), fieldName: "role", oldValue: nil, newValue: role.rawValue),
                Self.revisionChange(entityType: "artwork", entityID: id.uuidString.lowercased(), fieldName: "is_selected", oldValue: nil, newValue: role == .front ? "true" : "false")
            ].compactMap { $0 }
            try incrementRevision(changes: changes)
        }
        return .init(id: id, ownerType: "album", ownerID: albumID.description, role: role, localPath: localPath, source: source, isSelected: role == .front)
    }

    /// Updates an existing album-artwork record after its file has been copied
    /// into managed storage. The artwork identity and selection state remain
    /// unchanged; only the stored path and provenance source are replaced.
    public func migrateAlbumArtwork(_ artworkID: UUID, to localPath: String, source: String = "managed-migrated") throws -> Artwork {
        let trimmedPath = localPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedPath.isEmpty else { throw DatabaseError.invalidOperation("Artwork path cannot be blank.") }

        var ownerID: String?
        var role: ArtworkRole?
        var isSelected = false
        var oldPath: String?
        var oldSource: String?
        try transaction {
            let select = try Self.prepare("SELECT owner_id, role, is_selected, local_path, source FROM artwork WHERE id = ? AND owner_type = 'album';", on: connection)
            defer { sqlite3_finalize(select) }
            try Self.bind(artworkID.uuidString.lowercased(), at: 1, to: select)
            guard sqlite3_step(select) == SQLITE_ROW,
                  let rawOwnerID = Self.text(at: 0, from: select),
                  let rawRole = Self.text(at: 1, from: select),
                  let parsedRole = ArtworkRole(rawValue: rawRole) else {
                throw DatabaseError.notFound("Album artwork")
            }
            ownerID = rawOwnerID
            role = parsedRole
            isSelected = Self.int(at: 2, from: select) == 1
            oldPath = Self.text(at: 3, from: select)
            oldSource = Self.text(at: 4, from: select)

            let update = try Self.prepare("UPDATE artwork SET local_path = ?, source = ? WHERE id = ? AND owner_type = 'album';", on: connection)
            defer { sqlite3_finalize(update) }
            try Self.bind(trimmedPath, at: 1, to: update)
            try Self.bind(source, at: 2, to: update)
            try Self.bind(artworkID.uuidString.lowercased(), at: 3, to: update)
            try Self.stepDone(update, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Album artwork") }
            let changes = [
                Self.revisionChange(entityType: "artwork", entityID: artworkID.uuidString.lowercased(), fieldName: "local_path", oldValue: oldPath, newValue: trimmedPath),
                Self.revisionChange(entityType: "artwork", entityID: artworkID.uuidString.lowercased(), fieldName: "source", oldValue: oldSource, newValue: source)
            ].compactMap { $0 }
            try incrementRevision(changes: changes)
        }

        guard let ownerID, let role else { throw DatabaseError.invalidIdentifier("Album artwork owner") }
        return .init(id: artworkID, ownerType: "album", ownerID: ownerID, role: role, localPath: trimmedPath, source: source, isSelected: isSelected)
    }

    public func albumArtwork(albumID: AlbumID) throws -> [Artwork] {
        let statement = try Self.prepare("SELECT id, role, local_path, source, is_selected FROM artwork WHERE owner_type = 'album' AND owner_id = ? ORDER BY is_selected DESC, role;", on: connection)
        defer { sqlite3_finalize(statement) }; try Self.bind(albumID.description, at: 1, to: statement)
        var values: [Artwork] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let raw = Self.text(at: 0, from: statement), let id = UUID(uuidString: raw), let roleRaw = Self.text(at: 1, from: statement), let role = ArtworkRole(rawValue: roleRaw) else { throw DatabaseError.invalidIdentifier("artwork") }
            values.append(.init(id: id, ownerType: "album", ownerID: albumID.description, role: role, localPath: Self.text(at: 2, from: statement), source: Self.text(at: 3, from: statement) ?? "", isSelected: Self.int(at: 4, from: statement) == 1))
        }
        return values
    }

    /// Catalogue-only queue identity lookup. Chunked to stay within SQLite bind limits.
    public func playbackAlbumIDs(trackIDs: [TrackID]) throws -> [TrackID: AlbumID] {
        let ids = Array(Set(trackIDs))
        var values: [TrackID: AlbumID] = [:]
        for start in stride(from: 0, to: ids.count, by: 400) {
            try Task.checkCancellation()
            let batch = Array(ids[start..<min(start + 400, ids.count)])
            let placeholders = Array(repeating: "?", count: batch.count).joined(separator: ",")
            let statement = try Self.prepare("""
                SELECT track.id, album.id FROM track
                JOIN disc ON disc.id = track.disc_id
                JOIN album ON album.id = disc.album_id
                WHERE album.deleted_at IS NULL AND track.id IN (\(placeholders));
                """, on: connection)
            defer { sqlite3_finalize(statement) }
            for (index, id) in batch.enumerated() { try Self.bind(id.description, at: Int32(index + 1), to: statement) }
            var result = sqlite3_step(statement)
            while result == SQLITE_ROW {
                guard let rawTrack = Self.text(at: 0, from: statement), let trackUUID = UUID(uuidString: rawTrack),
                      let rawAlbum = Self.text(at: 1, from: statement), let albumUUID = UUID(uuidString: rawAlbum) else {
                    throw DatabaseError.invalidIdentifier("Playback album")
                }
                values[TrackID(rawValue: trackUUID)] = AlbumID(rawValue: albumUUID)
                result = sqlite3_step(statement)
            }
            guard result == SQLITE_DONE else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
        }
        return values
    }

    private func albumArtistNames() throws -> [AlbumID: [String]] {
        let artists = try Self.prepare("""
            SELECT album.id, COALESCE(NULLIF(TRIM(ac.credited_name), ''), contributor.name)
            FROM album
            LEFT JOIN album_contributor ac ON ac.album_id = album.id AND ac.role = 'albumArtist'
            LEFT JOIN contributor ON contributor.id = ac.contributor_id
            WHERE album.deleted_at IS NULL
            ORDER BY album.id, ac.position, contributor.name COLLATE NOCASE, contributor.id;
            """, on: connection)
        defer { sqlite3_finalize(artists) }
        var names: [AlbumID: [String]] = [:]
        var result = sqlite3_step(artists)
        while result == SQLITE_ROW {
            guard let raw = Self.text(at: 0, from: artists), let uuid = UUID(uuidString: raw) else { throw DatabaseError.invalidIdentifier("Browse album") }
            let id = AlbumID(rawValue: uuid)
            if names[id] == nil { names[id] = [] }
            if let name = Self.text(at: 1, from: artists), !names[id, default: []].contains(name) {
                names[id, default: []].append(name)
            }
            result = sqlite3_step(artists)
        }
        guard result == SQLITE_DONE else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
        return names
    }

    /// Two batched queries; no per-album query or filesystem access.
    public func albumBrowseSummaries() throws -> [AlbumID: AlbumBrowseSummary] {
        var values = try albumArtistNames().mapValues { names in
            AlbumBrowseSummary(artist: names.isEmpty ? nil : names.joined(separator: ", "))
        }

        let assets = try Self.prepare("""
            SELECT disc.album_id, track.id, digital_asset.availability, storage_root.id, storage_root.status
            FROM album JOIN disc ON disc.album_id = album.id JOIN track ON track.disc_id = disc.id
            LEFT JOIN digital_asset ON digital_asset.track_id = track.id
            LEFT JOIN storage_root ON storage_root.id = digital_asset.storage_root_id
            WHERE album.deleted_at IS NULL;
            """, on: connection)
        defer { sqlite3_finalize(assets) }
        var tracks: [AlbumID: [String: [DigitalAssetAvailability]]] = [:]
        while sqlite3_step(assets) == SQLITE_ROW {
            guard let raw = Self.text(at: 0, from: assets), let uuid = UUID(uuidString: raw),
                  let track = Self.text(at: 1, from: assets) else { throw DatabaseError.invalidIdentifier("Browse track") }
            let id = AlbumID(rawValue: uuid)
            if tracks[id]?[track] == nil { tracks[id, default: [:]][track] = [] }
            if let stored = Self.text(at: 2, from: assets).flatMap(DigitalAssetAvailability.init(rawValue:)) {
                values[id]?.hasDigitalAssets = true
                let status = Self.text(at: 4, from: assets).flatMap(StorageRootStatus.init(rawValue:))
                let effective: DigitalAssetAvailability = status == .available ? stored
                    : (status == .permissionRequired ? .permissionRequired : .rootOffline)
                tracks[id, default: [:]][track, default: []].append(effective)
            }
            if let root = Self.text(at: 3, from: assets).flatMap(UUID.init(uuidString:)) {
                values[id]?.storageRootIDs.insert(.init(rawValue: root))
            }
        }
        for (id, trackAssets) in tracks {
            if values[id]?.hasDigitalAssets == true {
                values[id]?.availability = .derive(expectedTrackCount: trackAssets.count, assetsByTrack: Array(trackAssets.values))
            }
        }
        return values
    }

    /// Loads selected front covers for active albums in one query.
    public func selectedFrontArtworkPaths() throws -> [AlbumID: String] {
        let statement = try Self.prepare(
            """
            SELECT artwork.owner_id, artwork.local_path
            FROM artwork
            JOIN album ON album.id = artwork.owner_id
            WHERE artwork.owner_type = 'album'
              AND artwork.role = 'front'
              AND artwork.is_selected = 1
              AND artwork.local_path IS NOT NULL
              AND album.deleted_at IS NULL;
            """,
            on: connection
        )
        defer { sqlite3_finalize(statement) }
        var values: [AlbumID: String] = [:]
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let rawAlbumID = Self.text(at: 0, from: statement),
                  let uuid = UUID(uuidString: rawAlbumID),
                  let path = Self.text(at: 1, from: statement),
                  !path.isEmpty else { continue }
            values[AlbumID(rawValue: uuid)] = path
        }
        return values
    }

    public func addAlbumAlias(albumID: AlbumID, name: String, kind: AlbumAliasKind, locale: String? = nil) throws -> AlbumAlias {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw ValidationError.requiredField("Alias") }
        let id = UUID()
        try transaction {
            let statement = try Self.prepare("INSERT INTO album_alias (id, album_id, name, locale, kind) VALUES (?, ?, ?, ?, ?);", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(id.uuidString.lowercased(), at: 1, to: statement); try Self.bind(albumID.description, at: 2, to: statement); try Self.bind(name, at: 3, to: statement); try Self.bind(locale, at: 4, to: statement); try Self.bind(kind.rawValue, at: 5, to: statement); try Self.stepDone(statement, connection: connection)
            let changes = [
                Self.revisionChange(entityType: "album_alias", entityID: id.uuidString.lowercased(), fieldName: "album_id", oldValue: nil, newValue: albumID.description),
                Self.revisionChange(entityType: "album_alias", entityID: id.uuidString.lowercased(), fieldName: "name", oldValue: nil, newValue: name),
                Self.revisionChange(entityType: "album_alias", entityID: id.uuidString.lowercased(), fieldName: "locale", oldValue: nil, newValue: locale),
                Self.revisionChange(entityType: "album_alias", entityID: id.uuidString.lowercased(), fieldName: "kind", oldValue: nil, newValue: kind.rawValue)
            ].compactMap { $0 }
            try incrementRevision(changes: changes)
        }
        return .init(id: id, albumID: albumID, name: name, locale: locale, kind: kind)
    }

    public func albumAliases(albumID: AlbumID) throws -> [AlbumAlias] {
        let statement = try Self.prepare("SELECT id, name, locale, kind FROM album_alias WHERE album_id = ? ORDER BY kind, name COLLATE NOCASE;", on: connection)
        defer { sqlite3_finalize(statement) }; try Self.bind(albumID.description, at: 1, to: statement)
        var values: [AlbumAlias] = []
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let raw = Self.text(at: 0, from: statement), let id = UUID(uuidString: raw), let kindRaw = Self.text(at: 3, from: statement), let kind = AlbumAliasKind(rawValue: kindRaw) else { throw DatabaseError.invalidIdentifier("album_alias") }
            values.append(.init(id: id, albumID: albumID, name: Self.text(at: 1, from: statement) ?? "", locale: Self.text(at: 2, from: statement), kind: kind))
        }
        return values
    }

    public func deleteAlbumAlias(_ aliasID: UUID) throws {
        try transaction {
            var albumID: String?
            var name: String?
            var locale: String?
            var kind: String?
            do {
                let existing = try Self.prepare("SELECT album_id, name, locale, kind FROM album_alias WHERE id = ?;", on: connection)
                defer { sqlite3_finalize(existing) }
                try Self.bind(aliasID.uuidString.lowercased(), at: 1, to: existing)
                guard sqlite3_step(existing) == SQLITE_ROW else { throw DatabaseError.notFound("Album alias") }
                albumID = Self.text(at: 0, from: existing)
                name = Self.text(at: 1, from: existing)
                locale = Self.text(at: 2, from: existing)
                kind = Self.text(at: 3, from: existing)
            }
            let statement = try Self.prepare("DELETE FROM album_alias WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }; try Self.bind(aliasID.uuidString.lowercased(), at: 1, to: statement); try Self.stepDone(statement, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Album alias") }
            let changes = [
                Self.revisionChange(entityType: "album_alias", entityID: aliasID.uuidString.lowercased(), fieldName: "album_id", oldValue: albumID, newValue: nil),
                Self.revisionChange(entityType: "album_alias", entityID: aliasID.uuidString.lowercased(), fieldName: "name", oldValue: name, newValue: nil),
                Self.revisionChange(entityType: "album_alias", entityID: aliasID.uuidString.lowercased(), fieldName: "locale", oldValue: locale, newValue: nil),
                Self.revisionChange(entityType: "album_alias", entityID: aliasID.uuidString.lowercased(), fieldName: "kind", oldValue: kind, newValue: nil)
            ].compactMap { $0 }
            try incrementRevision(changes: changes)
        }
    }

    /// Active box contents in membership order, read once for organization browsing.
    public func boxAlbumIDs() throws -> [BoxSetID: [AlbumID]] {
        let statement = try Self.prepare("""
            SELECT m.box_set_id, m.album_id FROM box_set_album m
            JOIN album a ON a.id = m.album_id AND a.deleted_at IS NULL
            JOIN box_set b ON b.id = m.box_set_id AND b.deleted_at IS NULL
            ORDER BY m.box_set_id, m.position, m.album_id;
            """, on: connection)
        defer { sqlite3_finalize(statement) }
        var result = [BoxSetID: [AlbumID]]()
        while true {
            let step = sqlite3_step(statement)
            if step == SQLITE_DONE { return result }
            guard step == SQLITE_ROW else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(try connection))) }
            guard let boxRaw = Self.text(at: 0, from: statement), let box = UUID(uuidString: boxRaw),
                  let albumRaw = Self.text(at: 1, from: statement), let album = UUID(uuidString: albumRaw) else {
                throw DatabaseError.invalidIdentifier("box_set_album")
            }
            result[.init(rawValue: box), default: []].append(.init(rawValue: album))
        }
    }

    public func addAlbum(_ albumID: AlbumID, to boxSetID: BoxSetID, at position: Int) throws {
        try transaction {
            guard try Self.exists("SELECT 1 FROM album WHERE id = ? AND deleted_at IS NULL;", value: albumID.description, on: connection) else { throw DatabaseError.notFound("Album") }
            guard try Self.exists("SELECT 1 FROM box_set WHERE id = ? AND deleted_at IS NULL;", value: boxSetID.description, on: connection) else { throw DatabaseError.notFound("Box set") }
            let membership = try Self.prepare("INSERT INTO box_set_album (box_set_id, album_id, position) VALUES (?, ?, ?);", on: connection)
            defer { sqlite3_finalize(membership) }
            try Self.bind(boxSetID.description, at: 1, to: membership)
            try Self.bind(albumID.description, at: 2, to: membership)
            try Self.bind(Int64(position), at: 3, to: membership)
            try Self.stepDone(membership, connection: connection)

            let update = try Self.prepare("UPDATE album SET has_cd = 1, physical_location_id = NULL, physical_location_unknown = 0, updated_at = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(update) }
            try Self.bind(Self.milliseconds(Date()), at: 1, to: update)
            try Self.bind(albumID.description, at: 2, to: update)
            try Self.stepDone(update, connection: connection)
            try incrementRevision()
        }
    }

    public func moveAlbum(_ albumID: AlbumID, to boxSetID: BoxSetID, at position: Int? = nil) throws {
        try transaction {
            guard try Self.exists("SELECT 1 FROM album WHERE id = ? AND deleted_at IS NULL;", value: albumID.description, on: connection) else { throw DatabaseError.notFound("Album") }
            guard try Self.exists("SELECT 1 FROM box_set WHERE id = ? AND deleted_at IS NULL;", value: boxSetID.description, on: connection) else { throw DatabaseError.notFound("Box set") }
            let delete = try Self.prepare("DELETE FROM box_set_album WHERE album_id = ?;", on: connection)
            defer { sqlite3_finalize(delete) }
            try Self.bind(albumID.description, at: 1, to: delete)
            try Self.stepDone(delete, connection: connection)
            let insert = try Self.prepare("INSERT INTO box_set_album (box_set_id, album_id, position) VALUES (?, ?, ?);", on: connection)
            defer { sqlite3_finalize(insert) }
            try Self.bind(boxSetID.description, at: 1, to: insert)
            try Self.bind(albumID.description, at: 2, to: insert)
            let resolvedPosition: Int
            if let position { resolvedPosition = position }
            else { resolvedPosition = try Self.nextBoxPosition(for: boxSetID, on: connection) }
            try Self.bind(Int64(resolvedPosition), at: 3, to: insert)
            try Self.stepDone(insert, connection: connection)
            let update = try Self.prepare("UPDATE album SET has_cd = 1, physical_location_id = NULL, physical_location_unknown = 0, updated_at = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(update) }
            try Self.bind(Self.milliseconds(Date()), at: 1, to: update)
            try Self.bind(albumID.description, at: 2, to: update)
            try Self.stepDone(update, connection: connection)
            try incrementRevision()
        }
    }

    public func removeAlbum(_ albumID: AlbumID, from boxSetID: BoxSetID, assigning locationID: PhysicalLocationID?, locationUnknown: Bool) throws {
        guard locationID != nil || locationUnknown else { throw DatabaseError.invalidOperation("Choose a physical location or explicitly mark the location unknown before removing an album from its box.") }
        guard !(locationID != nil && locationUnknown) else { throw DatabaseError.invalidOperation("Choose either a physical location or unknown location, not both.") }
        try transaction {
            let delete = try Self.prepare("DELETE FROM box_set_album WHERE box_set_id = ? AND album_id = ?;", on: connection)
            defer { sqlite3_finalize(delete) }
            try Self.bind(boxSetID.description, at: 1, to: delete)
            try Self.bind(albumID.description, at: 2, to: delete)
            try Self.stepDone(delete, connection: connection)
            guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Box-set membership") }
            let update = try Self.prepare("UPDATE album SET physical_location_id = ?, physical_location_unknown = ?, updated_at = ? WHERE id = ?;", on: connection)
            defer { sqlite3_finalize(update) }
            try Self.bind(locationID?.description, at: 1, to: update)
            try Self.bind(locationUnknown ? 1 : 0, at: 2, to: update)
            try Self.bind(Self.milliseconds(Date()), at: 3, to: update)
            try Self.bind(albumID.description, at: 4, to: update)
            try Self.stepDone(update, connection: connection)
            try incrementRevision()
        }
    }

    public func reorderAlbum(_ albumID: AlbumID, in boxSetID: BoxSetID, to newPosition: Int) throws {
        try transaction {
            try reorderBoxMember(albumID, in: boxSetID, to: newPosition)
        }
    }

    /// Move one visible member across its visible neighbor, preserving deleted memberships.
    /// Validate the displayed order atomically so a stale row cannot move the wrong album.
    public func reorderAlbum(_ albumID: AlbumID, in boxSetID: BoxSetID, adjacentTo neighborID: AlbumID, expectedAlbumIDs: [AlbumID]) throws {
        try transaction {
            guard try Self.exists("SELECT 1 FROM box_set WHERE id = ? AND deleted_at IS NULL;", value: boxSetID.description, on: connection) else { throw DatabaseError.notFound("Box set") }
            let activeIDs = try boxAlbumIDs()[boxSetID] ?? []
            guard activeIDs == expectedAlbumIDs,
                  let current = activeIDs.firstIndex(of: albumID), let neighbor = activeIDs.firstIndex(of: neighborID),
                  abs(current - neighbor) == 1 else {
                throw DatabaseError.invalidOperation("Box contents changed. Refresh the box and try again.")
            }
            let allIDs = try Self.boxMemberIDs(for: boxSetID, on: connection)
            guard let target = allIDs.firstIndex(of: neighborID) else { throw DatabaseError.notFound("Box-set membership") }
            try reorderBoxMember(albumID, in: boxSetID, to: target + 1)
        }
    }

    private func reorderBoxMember(_ albumID: AlbumID, in boxSetID: BoxSetID, to newPosition: Int) throws {
        var orderedIDs = try Self.boxMemberIDs(for: boxSetID, on: connection)
        guard let currentIndex = orderedIDs.firstIndex(of: albumID) else { throw DatabaseError.notFound("Box-set membership") }
        orderedIDs.remove(at: currentIndex)
        orderedIDs.insert(albumID, at: min(max(0, newPosition - 1), orderedIDs.count))
        let negate = try Self.prepare("UPDATE box_set_album SET position = -position WHERE box_set_id = ?;", on: connection)
        defer { sqlite3_finalize(negate) }
        try Self.bind(boxSetID.description, at: 1, to: negate)
        try Self.stepDone(negate, connection: connection)
        for (index, memberID) in orderedIDs.enumerated() {
            let statement = try Self.prepare("UPDATE box_set_album SET position = ? WHERE box_set_id = ? AND album_id = ?;", on: connection)
            defer { sqlite3_finalize(statement) }
            try Self.bind(Int64(index + 1), at: 1, to: statement)
            try Self.bind(boxSetID.description, at: 2, to: statement)
            try Self.bind(memberID.description, at: 3, to: statement)
            try Self.stepDone(statement, connection: connection)
        }
        try incrementRevision()
    }

    private func transaction(_ work: () throws -> Void) throws {
        try Self.execute("BEGIN IMMEDIATE;", on: connection)
        do {
            try work()
            try Self.execute("COMMIT;", on: connection)
        } catch {
            try? Self.execute("ROLLBACK;", on: connection)
            throw error
        }
    }

    private func incrementRevision(changes: [RevisionChange] = []) throws {
        try Self.execute("UPDATE catalogue_state SET catalogue_revision = catalogue_revision + 1 WHERE singleton_id = 1;", on: connection)
        let revision = try currentRevision()
        // Field-level rows intentionally reuse the marker timestamp so older
        // schema readers can continue to associate them with their revision.
        // Make that timestamp strictly increasing to avoid ambiguity when
        // several edits land in the same wall-clock millisecond.
        let latestEvent = try Self.prepare("SELECT COALESCE(MAX(occurred_at), 0) FROM edit_event;", on: connection)
        defer { sqlite3_finalize(latestEvent) }
        guard sqlite3_step(latestEvent) == SQLITE_ROW else { throw DatabaseError.invalidOperation("Unable to read latest catalogue activity timestamp") }
        let latestOccurredAt = Self.int(at: 0, from: latestEvent) ?? 0
        let occurredAt = max(Self.milliseconds(Date()), latestOccurredAt + 1)
        let statement = try Self.prepare("INSERT INTO edit_event (id, entity_type, entity_id, field_name, old_value, new_value, source, occurred_at) VALUES (?, 'catalogue', '1', 'catalogue_revision', ?, ?, 'mac', ?);", on: connection)
        defer { sqlite3_finalize(statement) }
        try Self.bind(UUID().uuidString.lowercased(), at: 1, to: statement)
        try Self.bind(String(revision - 1), at: 2, to: statement)
        try Self.bind(String(revision), at: 3, to: statement)
        try Self.bind(occurredAt, at: 4, to: statement)
        try Self.stepDone(statement, connection: connection)

        guard !changes.isEmpty else {
            try rebuildCatalogueSearchIndex()
            return
        }
        let changeStatement = try Self.prepare("INSERT INTO edit_event (id, entity_type, entity_id, field_name, old_value, new_value, source, occurred_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?);", on: connection)
        defer { sqlite3_finalize(changeStatement) }
        for change in changes {
            sqlite3_reset(changeStatement)
            sqlite3_clear_bindings(changeStatement)
            try Self.bind(UUID().uuidString.lowercased(), at: 1, to: changeStatement)
            try Self.bind(change.entityType, at: 2, to: changeStatement)
            try Self.bind(change.entityID, at: 3, to: changeStatement)
            try Self.bind(change.fieldName, at: 4, to: changeStatement)
            try Self.bind(change.oldValue, at: 5, to: changeStatement)
            try Self.bind(change.newValue, at: 6, to: changeStatement)
            try Self.bind(change.source, at: 7, to: changeStatement)
            try Self.bind(occurredAt, at: 8, to: changeStatement)
            try Self.stepDone(changeStatement, connection: connection)
        }
        try rebuildCatalogueSearchIndex()
    }

    private static func revisionChange(entityType: String, entityID: String, fieldName: String, oldValue: String?, newValue: String?, source: String = "mac") -> RevisionChange? {
        guard oldValue != newValue else { return nil }
        return .init(entityType: entityType, entityID: entityID, fieldName: fieldName, oldValue: oldValue, newValue: newValue, source: source)
    }

    private static func boolValue(_ value: Bool?) -> String? {
        value.map { $0 ? "true" : "false" }
    }

    private func rebuildCatalogueSearchIndex() throws {
        try Self.execute("DELETE FROM catalogue_search;", on: connection)
        let statements = [
            "INSERT INTO catalogue_search (owner_type, owner_id, content) SELECT 'album', id, trim(coalesce(title, '') || ' ' || coalesce(edition_label, '') || ' ' || coalesce(catalogue_number, '') || ' ' || coalesce(barcode, '')) FROM album WHERE deleted_at IS NULL;",
            "INSERT INTO catalogue_search (owner_type, owner_id, content) SELECT 'album', album_id, name FROM album_alias JOIN album ON album.id = album_alias.album_id WHERE album.deleted_at IS NULL;",
            "INSERT INTO catalogue_search (owner_type, owner_id, content) SELECT 'album', disc.album_id, track.title FROM track JOIN disc ON disc.id = track.disc_id JOIN album ON album.id = disc.album_id WHERE album.deleted_at IS NULL;",
            "INSERT INTO catalogue_search (owner_type, owner_id, content) SELECT 'album', album_contributor.album_id, trim(coalesce(contributor.name, '') || ' ' || coalesce(contributor.sort_name, '') || ' ' || coalesce(album_contributor.credited_name, '')) FROM album_contributor JOIN contributor ON contributor.id = album_contributor.contributor_id JOIN album ON album.id = album_contributor.album_id WHERE album.deleted_at IS NULL;",
            "INSERT INTO catalogue_search (owner_type, owner_id, content) SELECT 'album', disc.album_id, trim(coalesce(contributor.name, '') || ' ' || coalesce(contributor.sort_name, '') || ' ' || coalesce(track_contributor.credited_name, '')) FROM track_contributor JOIN track ON track.id = track_contributor.track_id JOIN disc ON disc.id = track.disc_id JOIN contributor ON contributor.id = track_contributor.contributor_id JOIN album ON album.id = disc.album_id WHERE album.deleted_at IS NULL;",
            "INSERT INTO catalogue_search (owner_type, owner_id, content) SELECT 'album', box_set_album.album_id, trim(coalesce(box_set.title, '') || ' ' || coalesce(box_set.edition_label, '')) FROM box_set_album JOIN box_set ON box_set.id = box_set_album.box_set_id JOIN album ON album.id = box_set_album.album_id WHERE album.deleted_at IS NULL;",
            "WITH RECURSIVE location_paths(id, path) AS (SELECT id, name FROM physical_location WHERE parent_id IS NULL UNION ALL SELECT child.id, location_paths.path || ' ' || child.name FROM physical_location child JOIN location_paths ON child.parent_id = location_paths.id) INSERT INTO catalogue_search (owner_type, owner_id, content) SELECT 'album', album.id, location_paths.path FROM album JOIN location_paths ON location_paths.id = album.physical_location_id WHERE album.deleted_at IS NULL;",
            "WITH RECURSIVE location_paths(id, path) AS (SELECT id, name FROM physical_location WHERE parent_id IS NULL UNION ALL SELECT child.id, location_paths.path || ' ' || child.name FROM physical_location child JOIN location_paths ON child.parent_id = location_paths.id) INSERT INTO catalogue_search (owner_type, owner_id, content) SELECT 'album', box_set_album.album_id, location_paths.path FROM box_set_album JOIN box_set ON box_set.id = box_set_album.box_set_id JOIN location_paths ON location_paths.id = box_set.physical_location_id JOIN album ON album.id = box_set_album.album_id WHERE album.deleted_at IS NULL;"
        ]
        for sql in statements { try Self.execute(sql, on: connection) }
    }

    private static func ftsQuery(for term: String) -> String {
        term.split(whereSeparator: { $0.isWhitespace }).map { token in
            let escaped = token.replacingOccurrences(of: "\"", with: "\"\"")
            return "\"\(escaped)\"*"
        }.joined(separator: " AND ")
    }

    private func incrementImportProgress(batchID: ImportBatchID, candidates: Int64, errors: Int64) throws {
        let statement = try Self.prepare("UPDATE import_batch SET processed_count = processed_count + 1, candidate_count = candidate_count + ?, error_count = error_count + ? WHERE id = ? AND status = 'scanning';", on: connection)
        defer { sqlite3_finalize(statement) }; try Self.bind(candidates, at: 1, to: statement); try Self.bind(errors, at: 2, to: statement); try Self.bind(batchID.description, at: 3, to: statement); try Self.stepDone(statement, connection: connection)
        guard try sqlite3_changes(connection) == 1 else { throw DatabaseError.notFound("Active import batch") }
    }

    private static let albumSelect = "SELECT id, title, edition_label, release_year, country_code, label_name, catalogue_number, barcode, remaster_year, media_format, disc_count, has_cd, physical_location_id, physical_location_unknown, physical_note, notes, rating, is_favourite, created_at, updated_at, deleted_at FROM album"
    private static let supersededImportBatchPartition = "CASE WHEN storage_root_id IS NOT NULL THEN storage_root_id || ':' || COALESCE(source_description, '') ELSE 'source:' || COALESCE(source_description, id) END"
    private static let supersededImportBatchCountSQL = "WITH ranked AS (SELECT id, ROW_NUMBER() OVER (PARTITION BY \(supersededImportBatchPartition) ORDER BY started_at DESC, id DESC) AS position FROM import_batch WHERE status != 'scanning') SELECT COUNT(*) FROM ranked WHERE position > 1;"
    private static let deleteSupersededImportBatchesSQL = "WITH ranked AS (SELECT id, ROW_NUMBER() OVER (PARTITION BY \(supersededImportBatchPartition) ORDER BY started_at DESC, id DESC) AS position FROM import_batch WHERE status != 'scanning') DELETE FROM import_batch WHERE id IN (SELECT id FROM ranked WHERE position > 1);"
    private static let orphanContributorCountSQL = "SELECT COUNT(*) FROM contributor WHERE NOT EXISTS (SELECT 1 FROM album_contributor WHERE album_contributor.contributor_id = contributor.id) AND NOT EXISTS (SELECT 1 FROM track_contributor WHERE track_contributor.contributor_id = contributor.id);"
    private static let protectedLocationCTE = "WITH RECURSIVE protected(id) AS (SELECT physical_location_id FROM album WHERE physical_location_id IS NOT NULL UNION SELECT physical_location_id FROM box_set WHERE physical_location_id IS NOT NULL UNION SELECT physical_location.parent_id FROM physical_location JOIN protected ON physical_location.id = protected.id WHERE physical_location.parent_id IS NOT NULL)"
    private static let unusedLocationCountSQL = "\(protectedLocationCTE) SELECT COUNT(*) FROM physical_location WHERE id NOT IN (SELECT id FROM protected);"
    private static let deleteUnusedLeafLocationsSQL = "\(protectedLocationCTE) DELETE FROM physical_location WHERE id NOT IN (SELECT id FROM protected) AND NOT EXISTS (SELECT 1 FROM physical_location child WHERE child.parent_id = physical_location.id);"
    private static func csvValue(_ value: String) -> String { "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\"" }

    private static func album(from statement: OpaquePointer) throws -> Album {
        guard let rawID = text(at: 0, from: statement), let uuid = UUID(uuidString: rawID) else { throw DatabaseError.invalidIdentifier("album.id") }
        let title = text(at: 1, from: statement) ?? ""
        let physicalLocationID = text(at: 12, from: statement).flatMap(UUID.init(uuidString:)).map(PhysicalLocationID.init(rawValue:))
        return Album(
            id: .init(rawValue: uuid),
            from: .init(
                title: title,
                editionLabel: text(at: 2, from: statement),
                releaseYear: int(at: 3, from: statement).map(Int.init),
                countryCode: text(at: 4, from: statement),
                labelName: text(at: 5, from: statement),
                catalogueNumber: text(at: 6, from: statement),
                barcode: text(at: 7, from: statement),
                remasterYear: int(at: 8, from: statement).map(Int.init),
                mediaFormat: text(at: 9, from: statement),
                discCount: Int(int(at: 10, from: statement) ?? 1),
                hasCD: int(at: 11, from: statement) == 1,
                physicalLocationID: physicalLocationID,
                isPhysicalLocationUnknown: int(at: 13, from: statement) == 1,
                physicalNote: text(at: 14, from: statement),
                notes: text(at: 15, from: statement),
                rating: int(at: 16, from: statement).map(Int.init),
                isFavourite: int(at: 17, from: statement) == 1
            ),
            createdAt: date(fromMilliseconds: int(at: 18, from: statement) ?? 0),
            updatedAt: date(fromMilliseconds: int(at: 19, from: statement) ?? 0),
            deletedAt: int(at: 20, from: statement).map(date(fromMilliseconds:))
        )
    }

    private static func execute(_ sql: String, on connection: OpaquePointer) throws {
        var error: UnsafeMutablePointer<CChar>?
        guard sqlite3_exec(connection, sql, nil, nil, &error) == SQLITE_OK else {
            defer { sqlite3_free(error) }
            throw DatabaseError.sqlite(message: error.map { String(cString: $0) } ?? String(cString: sqlite3_errmsg(connection)))
        }
    }

    private static func prepare(_ sql: String, on connection: OpaquePointer) throws -> OpaquePointer {
        var statement: OpaquePointer?
        guard sqlite3_prepare_v2(connection, sql, -1, &statement, nil) == SQLITE_OK, let statement else {
            throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(connection)))
        }
        return statement
    }

    private static func bind(_ value: String?, at index: Int32, to statement: OpaquePointer) throws {
        let result: Int32
        if let value { result = value.withCString { sqlite3_bind_text(statement, index, $0, -1, sqliteTransient) } }
        else { result = sqlite3_bind_null(statement, index) }
        guard result == SQLITE_OK else { throw DatabaseError.sqlite(message: "Unable to bind SQLite string value.") }
    }

    private static func bind(_ value: Int64?, at index: Int32, to statement: OpaquePointer) throws {
        let result = value.map { sqlite3_bind_int64(statement, index, $0) } ?? sqlite3_bind_null(statement, index)
        guard result == SQLITE_OK else { throw DatabaseError.sqlite(message: "Unable to bind SQLite integer value.") }
    }

    private static func bind(_ value: Double, at index: Int32, to statement: OpaquePointer) throws {
        guard sqlite3_bind_double(statement, index, value) == SQLITE_OK else { throw DatabaseError.sqlite(message: "Unable to bind SQLite decimal value.") }
    }

    private static func bind(_ value: Data?, at index: Int32, to statement: OpaquePointer) throws {
        let result: Int32
        if let value { result = value.withUnsafeBytes { sqlite3_bind_blob(statement, index, $0.baseAddress, Int32(value.count), sqliteTransient) } }
        else { result = sqlite3_bind_null(statement, index) }
        guard result == SQLITE_OK else { throw DatabaseError.sqlite(message: "Unable to bind SQLite data value.") }
    }

    private static func data(at column: Int32, from statement: OpaquePointer) -> Data? {
        let count = Int(sqlite3_column_bytes(statement, column))
        guard count > 0, let pointer = sqlite3_column_blob(statement, column) else { return nil }
        return Data(bytes: pointer, count: count)
    }

    private static func stepDone(_ statement: OpaquePointer, connection: OpaquePointer) throws {
        guard sqlite3_step(statement) == SQLITE_DONE else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(connection))) }
    }

    private static func scalarInt(_ sql: String, on connection: OpaquePointer) throws -> Int64 {
        let statement = try prepare(sql, on: connection)
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { throw DatabaseError.sqlite(message: "Expected a SQLite scalar result.") }
        return sqlite3_column_int64(statement, 0)
    }

    private static func textResult(_ sql: String, on connection: OpaquePointer) -> String? {
        guard let statement = try? prepare(sql, on: connection) else { return nil }
        defer { sqlite3_finalize(statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { return nil }
        return text(at: 0, from: statement)
    }

    private static func exists(_ sql: String, value: String, on connection: OpaquePointer) throws -> Bool {
        let statement = try prepare(sql, on: connection)
        defer { sqlite3_finalize(statement) }
        try bind(value, at: 1, to: statement)
        return sqlite3_step(statement) == SQLITE_ROW
    }

    /// Embedded tags are advisory during import. Preserve a positive unique number, but do
    /// not let duplicated (or zero) tags abort the whole approved proposal transaction.
    private static func importAttachmentContext(
        proposalID: UUID,
        albumID: AlbumID,
        on connection: OpaquePointer,
    ) throws -> ImportAttachmentContext {
        let proposal = try prepare("""
            SELECT proposal.status, proposal.created_album_id, batch.storage_root_id,
                   proposal.track_count, album.title
            FROM import_release_proposal proposal
            JOIN import_batch batch ON batch.id = proposal.batch_id
            JOIN album ON album.id = ? AND album.deleted_at IS NULL
            WHERE proposal.id = ?;
            """, on: connection)
        defer { sqlite3_finalize(proposal) }
        try bind(albumID.description, at: 1, to: proposal)
        try bind(proposalID.uuidString.lowercased(), at: 2, to: proposal)
        guard sqlite3_step(proposal) == SQLITE_ROW,
              let rawStatus = text(at: 0, from: proposal),
              let status = ImportProposalStatus(rawValue: rawStatus)
        else { throw DatabaseError.notFound("Import proposal or target album") }
        let createdAlbumID = text(at: 1, from: proposal)
            .flatMap(UUID.init(uuidString:))
            .map(AlbumID.init(rawValue:))
        let rootID = text(at: 2, from: proposal)
            .flatMap(UUID.init(uuidString:))
            .map(StorageRootID.init(rawValue:))
        let expectedTrackCount = Int(int(at: 3, from: proposal) ?? 0)
        let albumTitle = text(at: 4, from: proposal) ?? ""

        let candidateRows = try prepare("SELECT id, proposed_payload, metadata_payload FROM import_candidate WHERE proposal_id = ? ORDER BY rowid;", on: connection)
        defer { sqlite3_finalize(candidateRows) }
        try bind(proposalID.uuidString.lowercased(), at: 1, to: candidateRows)
        var rawCandidateCount = 0
        var candidates: [ImportedAttachmentCandidate] = []
        while sqlite3_step(candidateRows) == SQLITE_ROW {
            rawCandidateCount += 1
            guard let rawID = text(at: 0, from: candidateRows),
                  let id = UUID(uuidString: rawID),
                  let payloadData = data(at: 1, from: candidateRows),
                  let payload = try? JSONDecoder().decode(ImportCandidatePayload.self, from: payloadData),
                  let metadataData = data(at: 2, from: candidateRows),
                  let metadata = try? JSONDecoder().decode(EmbeddedMetadataPayload.self, from: metadataData)
            else { continue }
            candidates.append(.init(id: .init(rawValue: id), payload: payload, metadata: metadata))
        }
        candidates.sort(by: importedAttachmentCandidateOrder)

        let catalogueRows = try prepare("""
            SELECT disc.id, disc.number, track.id, track.number, track.title
            FROM disc
            LEFT JOIN track ON track.disc_id = disc.id
            WHERE disc.album_id = ?
            ORDER BY disc.number, track.number, track.id;
            """, on: connection)
        defer { sqlite3_finalize(catalogueRows) }
        try bind(albumID.description, at: 1, to: catalogueRows)
        var existingDiscIDs: [Int: DiscID] = [:]
        var existingTracks: [CatalogueAttachmentTrack] = []
        while sqlite3_step(catalogueRows) == SQLITE_ROW {
            guard let rawDiscID = text(at: 0, from: catalogueRows),
                  let discUUID = UUID(uuidString: rawDiscID)
            else { throw DatabaseError.invalidIdentifier("disc.id") }
            let discNumber = Int(int(at: 1, from: catalogueRows) ?? 1)
            existingDiscIDs[discNumber] = .init(rawValue: discUUID)
            guard let rawTrackID = text(at: 2, from: catalogueRows),
                  let trackUUID = UUID(uuidString: rawTrackID)
            else { continue }
            existingTracks.append(.init(
                discNumber: discNumber,
                id: .init(rawValue: trackUUID),
                number: Int(int(at: 3, from: catalogueRows) ?? 0),
                title: text(at: 4, from: catalogueRows) ?? ""
            ))
        }
        return .init(
            status: status,
            createdAlbumID: createdAlbumID,
            rootID: rootID,
            expectedTrackCount: expectedTrackCount,
            rawCandidateCount: rawCandidateCount,
            albumTitle: albumTitle,
            candidates: candidates,
            existingDiscIDs: existingDiscIDs,
            existingTracks: existingTracks
        )
    }

    private static func importAttachmentPreview(
        proposalID: UUID,
        albumID: AlbumID,
        context: ImportAttachmentContext,
        on connection: OpaquePointer,
    ) throws -> ImportAttachmentPreview {
        let mode: ImportAttachmentMode = context.existingTracks.isEmpty ? .populateEmptyAlbum : .attachToExistingTracks
        var problems: [String] = []
        if let createdAlbumID = context.createdAlbumID {
            problems.append(createdAlbumID == albumID
                ? "This proposal is already attached to this catalogue album."
                : "This proposal has already been added to another catalogue album.")
        }
        if context.rootID == nil { problems.append("The import batch no longer has a registered music folder.") }
        if context.rawCandidateCount == 0 { problems.append("The proposal contains no audio candidates.") }
        if context.candidates.count != context.rawCandidateCount {
            problems.append("One or more imported files has unreadable metadata. Read metadata again before attaching it.")
        }
        if context.expectedTrackCount > 0, context.rawCandidateCount != context.expectedTrackCount {
            problems.append("The proposal expects \(context.expectedTrackCount) tracks but contains \(context.rawCandidateCount) imported files.")
        }
        if let rootID = context.rootID {
            for candidate in context.candidates where try importedAssetPathExists(candidate: candidate, rootID: rootID, on: connection) {
                problems.append("\(candidate.payload.relativePath) is already attached to the catalogue.")
                break
            }
        }

        let incomingDiscNumbers = Set(context.candidates.map(\.discNumber))
        let existingDiscNumbers = Set(context.existingDiscIDs.keys)
        var pairs: [ImportAttachmentPair] = []
        if mode == .populateEmptyAlbum {
            if !existingDiscNumbers.isEmpty, existingDiscNumbers != incomingDiscNumbers {
                problems.append("The empty target album's disc numbers do not match the imported release.")
            }
            pairs = context.candidates.map { candidate in
                .init(
                    candidateID: candidate.id,
                    discNumber: candidate.discNumber,
                    importedTrackNumber: candidate.preferredTrackNumber,
                    importedTitle: candidate.title,
                    relativePath: candidate.payload.relativePath,
                    catalogueTrackID: nil,
                    catalogueTrackNumber: nil,
                    catalogueTitle: nil
                )
            }
        } else {
            let catalogueDiscNumbers = Set(context.existingTracks.map(\.discNumber))
            if incomingDiscNumbers != catalogueDiscNumbers {
                problems.append("Imported discs \(incomingDiscNumbers.sorted()) do not match catalogue discs \(catalogueDiscNumbers.sorted()).")
            }
            for discNumber in incomingDiscNumbers.union(catalogueDiscNumbers).sorted() {
                let imported = context.candidates.filter { $0.discNumber == discNumber }
                let catalogue = context.existingTracks
                    .filter { $0.discNumber == discNumber }
                    .sorted { $0.number == $1.number ? $0.id.description < $1.id.description : $0.number < $1.number }
                guard imported.count == catalogue.count else {
                    problems.append("Disc \(discNumber) has \(imported.count) imported files but \(catalogue.count) catalogue tracks.")
                    continue
                }
                pairs.append(contentsOf: zip(imported, catalogue).map { candidate, track in
                    .init(
                        candidateID: candidate.id,
                        discNumber: discNumber,
                        importedTrackNumber: candidate.preferredTrackNumber,
                        importedTitle: candidate.title,
                        relativePath: candidate.payload.relativePath,
                        catalogueTrackID: track.id,
                        catalogueTrackNumber: track.number,
                        catalogueTitle: track.title
                    )
                })
            }
        }
        if pairs.count != context.candidates.count, problems.isEmpty {
            problems.append("Not every imported file could be paired with a catalogue track.")
        }
        let compatible = problems.isEmpty
        let message: String
        if compatible {
            message = mode == .populateEmptyAlbum
                ? "This album is empty. The imported disc and track structure will be created without changing the album's title or edition metadata."
                : "Every imported file has one catalogue-track destination. Review all pairs before attaching the digital files."
        } else {
            message = problems.joined(separator: " ")
        }
        return .init(
            proposalID: proposalID,
            albumID: albumID,
            albumTitle: context.albumTitle,
            mode: mode,
            pairs: pairs,
            isCompatible: compatible,
            compatibilityMessage: message
        )
    }

    private static func importedAttachmentCandidateOrder(_ left: ImportedAttachmentCandidate, _ right: ImportedAttachmentCandidate) -> Bool {
        if left.discNumber != right.discNumber { return left.discNumber < right.discNumber }
        let leftTrack = left.preferredTrackNumber ?? Int.max
        let rightTrack = right.preferredTrackNumber ?? Int.max
        if leftTrack != rightTrack { return leftTrack < rightTrack }
        let pathOrder = left.payload.relativePath.localizedStandardCompare(right.payload.relativePath)
        if pathOrder != .orderedSame { return pathOrder == .orderedAscending }
        return left.id.description < right.id.description
    }

    private static func importedAssetPathExists(candidate: ImportedAttachmentCandidate, rootID: StorageRootID, on connection: OpaquePointer) throws -> Bool {
        let statement = try prepare("SELECT 1 FROM digital_asset WHERE storage_root_id = ? AND relative_path = ? AND COALESCE(cue_start_ms, -1) = COALESCE(?, -1) LIMIT 1;", on: connection)
        defer { sqlite3_finalize(statement) }
        try bind(rootID.description, at: 1, to: statement)
        try bind(candidate.payload.relativePath, at: 2, to: statement)
        try bind(candidate.payload.cueStartMilliseconds.map(Int64.init), at: 3, to: statement)
        return sqlite3_step(statement) == SQLITE_ROW
    }

    private static func importedAssetAvailability(rootID: StorageRootID, on connection: OpaquePointer) throws -> String {
        let statement = try prepare("SELECT status FROM storage_root WHERE id = ?;", on: connection)
        defer { sqlite3_finalize(statement) }
        try bind(rootID.description, at: 1, to: statement)
        guard sqlite3_step(statement) == SQLITE_ROW else { throw DatabaseError.notFound("Storage root") }
        return text(at: 0, from: statement) == StorageRootStatus.available.rawValue
            ? DigitalAssetAvailability.available.rawValue
            : DigitalAssetAvailability.rootOffline.rawValue
    }

    private static func insertImportedAsset(
        candidate: ImportedAttachmentCandidate,
        trackID: TrackID,
        rootID: StorageRootID,
        availability: String,
        on connection: OpaquePointer,
    ) throws {
        guard !(try importedAssetPathExists(candidate: candidate, rootID: rootID, on: connection)) else {
            throw DatabaseError.invalidOperation("\(candidate.payload.relativePath) is already attached to the catalogue.")
        }
        let asset = try prepare("INSERT INTO digital_asset (id, track_id, storage_root_id, relative_path, file_size, modified_at, duration_ms, codec, container, sample_rate_hz, bit_depth, channel_count, origin, availability, embedded_metadata_payload, cue_start_ms, cue_end_ms) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?);", on: connection)
        defer { sqlite3_finalize(asset) }
        try bind(DigitalAssetID().description, at: 1, to: asset)
        try bind(trackID.description, at: 2, to: asset)
        try bind(rootID.description, at: 3, to: asset)
        try bind(candidate.payload.relativePath, at: 4, to: asset)
        try bind(candidate.payload.fileSize, at: 5, to: asset)
        try bind(candidate.payload.modifiedAt.map(milliseconds), at: 6, to: asset)
        try bind(candidate.metadata.durationMilliseconds.map(Int64.init), at: 7, to: asset)
        try bind(candidate.metadata.codec, at: 8, to: asset)
        try bind(URL(fileURLWithPath: candidate.payload.relativePath).pathExtension.lowercased(), at: 9, to: asset)
        try bind(candidate.metadata.sampleRateHz.map(Int64.init), at: 10, to: asset)
        try bind(candidate.metadata.bitDepth.map(Int64.init), at: 11, to: asset)
        try bind(candidate.metadata.channelCount.map(Int64.init), at: 12, to: asset)
        try bind(DigitalAssetOrigin.localOther.rawValue, at: 13, to: asset)
        try bind(availability, at: 14, to: asset)
        try bind(try JSONEncoder().encode(candidate.metadata), at: 15, to: asset)
        try bind(candidate.payload.cueStartMilliseconds.map(Int64.init), at: 16, to: asset)
        try bind(candidate.payload.cueEndMilliseconds.map(Int64.init), at: 17, to: asset)
        try stepDone(asset, connection: connection)
    }

    private static func importedTrackNumber(
        preferredNumber: Int?,
        discID: DiscID,
        on connection: OpaquePointer,
    ) throws -> Int {
        guard let preferredNumber, preferredNumber > 0 else {
            return try nextNumber(
                "SELECT COALESCE(MAX(number), 0) + 1 FROM track WHERE disc_id = ?;",
                ownerID: discID.description,
                on: connection,
            )
        }
        let existing = try prepare("SELECT 1 FROM track WHERE disc_id = ? AND number = ?;", on: connection)
        defer { sqlite3_finalize(existing) }
        try bind(discID.description, at: 1, to: existing)
        try bind(Int64(preferredNumber), at: 2, to: existing)
        if sqlite3_step(existing) != SQLITE_ROW { return preferredNumber }
        return try nextNumber(
            "SELECT COALESCE(MAX(number), 0) + 1 FROM track WHERE disc_id = ?;",
            ownerID: discID.description,
            on: connection,
        )
    }

    /// SQLite checks UNIQUE(disc_id, number) after each updated row. Move the affected
    /// rows out of the normal range first, then bring them back one position earlier.
    private static func closeTrackNumberGap(discID: String, after number: Int64, on connection: OpaquePointer) throws {
        let lift = try prepare("UPDATE track SET number = number + 1000000 WHERE disc_id = ? AND number > ?;", on: connection)
        defer { sqlite3_finalize(lift) }
        try bind(discID, at: 1, to: lift); try bind(number, at: 2, to: lift); try stepDone(lift, connection: connection)
        let settle = try prepare("UPDATE track SET number = number - 1000001 WHERE disc_id = ? AND number > 1000000;", on: connection)
        defer { sqlite3_finalize(settle) }
        try bind(discID, at: 1, to: settle); try stepDone(settle, connection: connection)
    }

    private static func closeDiscNumberGap(albumID: String, after number: Int64, on connection: OpaquePointer) throws {
        let lift = try prepare("UPDATE disc SET number = number + 1000000 WHERE album_id = ? AND number > ?;", on: connection)
        defer { sqlite3_finalize(lift) }
        try bind(albumID, at: 1, to: lift); try bind(number, at: 2, to: lift); try stepDone(lift, connection: connection)
        let settle = try prepare("UPDATE disc SET number = number - 1000001 WHERE album_id = ? AND number > 1000000;", on: connection)
        defer { sqlite3_finalize(settle) }
        try bind(albumID, at: 1, to: settle); try stepDone(settle, connection: connection)
    }

    private static func addImportedAlbumArtist(named name: String, to albumID: AlbumID, on connection: OpaquePointer) throws {
        let lookup = try prepare("SELECT id FROM contributor WHERE name = ? COLLATE NOCASE LIMIT 1;", on: connection)
        defer { sqlite3_finalize(lookup) }
        try bind(name, at: 1, to: lookup)
        let contributorID: String
        if sqlite3_step(lookup) == SQLITE_ROW, let existing = text(at: 0, from: lookup) {
            contributorID = existing
        } else {
            contributorID = ContributorID().description
            let now = milliseconds(Date())
            let insert = try prepare("INSERT INTO contributor (id, name, created_at, updated_at) VALUES (?, ?, ?, ?);", on: connection)
            defer { sqlite3_finalize(insert) }
            try bind(contributorID, at: 1, to: insert); try bind(name, at: 2, to: insert); try bind(now, at: 3, to: insert); try bind(now, at: 4, to: insert); try stepDone(insert, connection: connection)
        }
        let credit = try prepare("INSERT INTO album_contributor (album_id, contributor_id, role, position) VALUES (?, ?, ?, 0);", on: connection)
        defer { sqlite3_finalize(credit) }
        try bind(albumID.description, at: 1, to: credit); try bind(contributorID, at: 2, to: credit); try bind(ContributorRole.albumArtist.rawValue, at: 3, to: credit); try stepDone(credit, connection: connection)
    }

    private static func nextBoxPosition(for boxSetID: BoxSetID, on connection: OpaquePointer) throws -> Int {
        let statement = try prepare("SELECT COALESCE(MAX(position), 0) + 1 FROM box_set_album WHERE box_set_id = ?;", on: connection)
        defer { sqlite3_finalize(statement) }
        try bind(boxSetID.description, at: 1, to: statement)
        guard sqlite3_step(statement) == SQLITE_ROW else { throw DatabaseError.sqlite(message: "Unable to determine the next box-set position.") }
        return Int(sqlite3_column_int64(statement, 0))
    }

    private static func nextNumber(_ sql: String, ownerID: String, on connection: OpaquePointer, additionalValue: String? = nil) throws -> Int {
        let statement = try prepare(sql, on: connection)
        defer { sqlite3_finalize(statement) }
        try bind(ownerID, at: 1, to: statement)
        if let additionalValue { try bind(additionalValue, at: 2, to: statement) }
        guard sqlite3_step(statement) == SQLITE_ROW else { throw DatabaseError.sqlite(message: "Unable to determine the next position.") }
        return Int(sqlite3_column_int64(statement, 0))
    }

    private static func boxPosition(for boxSetID: BoxSetID, albumID: AlbumID, on connection: OpaquePointer) throws -> Int {
        let statement = try prepare("SELECT position FROM box_set_album WHERE box_set_id = ? AND album_id = ?;", on: connection)
        defer { sqlite3_finalize(statement) }
        try bind(boxSetID.description, at: 1, to: statement)
        try bind(albumID.description, at: 2, to: statement)
        guard sqlite3_step(statement) == SQLITE_ROW else { throw DatabaseError.notFound("Box-set membership") }
        return Int(sqlite3_column_int64(statement, 0))
    }

    private static func boxMemberIDs(for boxSetID: BoxSetID, on connection: OpaquePointer) throws -> [AlbumID] {
        let statement = try prepare("SELECT album_id FROM box_set_album WHERE box_set_id = ? ORDER BY position;", on: connection)
        defer { sqlite3_finalize(statement) }
        try bind(boxSetID.description, at: 1, to: statement)
        var ids: [AlbumID] = []
        var status = sqlite3_step(statement)
        while status == SQLITE_ROW {
            guard let rawID = text(at: 0, from: statement), let uuid = UUID(uuidString: rawID) else { throw DatabaseError.invalidIdentifier("box_set_album.album_id") }
            ids.append(.init(rawValue: uuid))
            status = sqlite3_step(statement)
        }
        guard status == SQLITE_DONE else { throw DatabaseError.sqlite(message: String(cString: sqlite3_errmsg(connection))) }
        return ids
    }

    private static func text(at column: Int32, from statement: OpaquePointer) -> String? {
        guard let value = sqlite3_column_text(statement, column) else { return nil }
        return String(cString: value)
    }

    private static func int(at column: Int32, from statement: OpaquePointer) -> Int64? {
        sqlite3_column_type(statement, column) == SQLITE_NULL ? nil : sqlite3_column_int64(statement, column)
    }

    private static func milliseconds(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1_000).rounded()) }
    private static func date(fromMilliseconds milliseconds: Int64) -> Date { Date(timeIntervalSince1970: TimeInterval(milliseconds) / 1_000) }
}
