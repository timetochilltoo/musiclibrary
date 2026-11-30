import Combine
import Foundation
import MusicDomain
import MusicPersistence
import UniformTypeIdentifiers

public struct ImportProposalPreview: Sendable {
    public let trackTitles: [String]
    public let artworkURL: URL?

    public init(trackTitles: [String], artworkURL: URL?) {
        self.trackTitles = trackTitles
        self.artworkURL = artworkURL
    }
}

@MainActor
public final class LibraryStore: ObservableObject {
    @Published public private(set) var albums: [Album] = []
    @Published public private(set) var catalogueAlbums: [Album] = []
    @Published public private(set) var deletedAlbums: [Album] = []
    @Published public private(set) var contributors: [Contributor] = []
    @Published public private(set) var locations: [PhysicalLocation] = []
    @Published public private(set) var boxSets: [BoxSet] = []
    @Published public private(set) var boxAlbumIDs: [BoxSetID: [AlbumID]] = [:]
    @Published public private(set) var deletedBoxSets: [BoxSet] = []
    @Published public private(set) var storageRoots: [StorageRoot] = []
    @Published public private(set) var storageRootLocalities: [StorageRootID: StorageRootLocality] = [:]

    public var localStorageRootIDs: Set<StorageRootID> {
        Set(storageRoots.filter { $0.status == .available && storageRootLocalities[$0.id] == .local }.map(\.id))
    }
    @Published public private(set) var localAlbumIDs: Set<AlbumID> = []
    @Published public private(set) var publishedAlbumIDs: Set<AlbumID> = []
    @Published public private(set) var albumFrontArtworkPaths: [AlbumID: String] = [:]
    @Published public private(set) var contributorBrowseSummaries: [ContributorID: ContributorBrowseSummary] = [:]
    @Published public private(set) var albumBrowseSummaries: [AlbumID: AlbumBrowseSummary] = [:]
    @Published public private(set) var albumMusicBrainzReleaseIDs: [AlbumID: String] = [:]
    @Published public private(set) var importBatches: [ImportBatch] = []
    @Published public private(set) var importScanProgress: [ImportBatchID: ImportScanProgress] = [:]
    @Published public private(set) var libraryHealthIssues: [LibraryHealthIssue] = []
    @Published public private(set) var playlists: [Playlist] = []
    @Published public private(set) var playlistContents: [PlaylistID: [PlaylistItem]] = [:]
    @Published public private(set) var trackBrowseSummaries: [TrackBrowseSummary] = []
    @Published public private(set) var deletedPlaylists: [Playlist] = []
    @Published public private(set) var duplicateAssets: [AssetDuplicate] = []
    @Published public private(set) var relinkProposals: [AssetRelinkProposal] = []
    @Published public private(set) var recentCatalogueActivity: [CatalogueActivity] = []
    @Published public private(set) var isReady = false
    @Published public private(set) var errorMessage: String?
    @Published public private(set) var snapshotDestinationPath: String?
    @Published public private(set) var snapshotPublishStatus = "Snapshot destination not configured"
    @Published public private(set) var catalogueRevision: Int64 = 0
    /// Session identity for the currently installed catalogue. Revision values
    /// may repeat after restore.
    @Published public private(set) var catalogueInstallationID = UUID()
    @Published public private(set) var lastPublishedRevision: Int64?
    @Published public private(set) var lastPublishedAt: Date?
    @Published public private(set) var lastSnapshotPublishFailure: String?
    @Published public private(set) var isSnapshotPublishPending = false
    @Published public private(set) var masterBackupStatus = "Master backup destination not configured"
    @Published public private(set) var catalogueMaintenanceStatus = "No catalogue cleanup has been run"
    @Published public private(set) var transferActivity = LibraryTransferActivity()
    @Published public private(set) var catalogueMaintenancePhase: CatalogueMaintenancePhase = .open
    @Published public private(set) var recoveryReviewMessage: String?
    public var recoveryRequiresReview: Bool { recoveryReviewMessage != nil }

    private var database: MusicDatabase?
    private var startGate = LibraryStartGate()
    private var scanTasks: [ImportBatchID: Task<Void, Never>] = [:]
    private var isTagWriteRunning = false
    private var snapshotPublishTask: Task<Void, Never>?
    private var dailyMasterBackupTask: Task<Void, Never>?
    private var scheduledDailyBackupRevision: Int64?
    private var managedArtworkStore: ManagedArtworkStore?
    private let snapshotDestinationBookmarkKey = "MusicLibrary.snapshotDestinationBookmark"
    private let snapshotPublicationInvalidatedKey = "MusicLibrary.snapshotPublicationInvalidated"
    private let lastPublishedRevisionKey = "MusicLibrary.lastPublishedRevision"
    private let lastPublishedAtKey = "MusicLibrary.lastPublishedAt"
    private let lastSnapshotPublishFailureKey = "MusicLibrary.lastSnapshotPublishFailure"
    private let lastMasterBackupRevisionKey = "MusicLibrary.lastMasterBackupRevision"
    private let lastMasterBackupAtKey = "MusicLibrary.lastMasterBackupAt"
    private var publicationSchedule = SnapshotPublicationSchedule()
    let transferQueue = LibraryTransferQueue()
    // Restore, cleanup and reset reserve maintenance through publication.
    let catalogueAdmission = CatalogueAdmission()
    #if DEBUG
    private var maintenanceFixtureRelease: CheckedContinuation<Void, Never>?

    public static func makeMaintenanceFixture() async throws -> (store: LibraryStore, archive: URL) {
        let directory = FileManager.default.temporaryDirectory.appending(path: "MusicLibraryMaintenanceFixture-\(UUID())")
        let store = try await LibraryStore(recoveryFixtureDirectory: directory)
        let album = try await store.addAlbum(.init(title: "Archived fixture album"))
        let archive = try await store.exportCompleteCatalogueArchive(to: directory.appending(path: "Exports"))
        try await store.updateAlbum(album.id, with: .init(title: "Live fixture album"))
        return (store, archive)
    }

    public func holdMaintenanceFixtureReader() async throws {
        guard recoveryFixtureDirectory != nil, maintenanceFixtureRelease == nil else { return }
        try await withCatalogueUse { _, _ in
            await withCheckedContinuation { maintenanceFixtureRelease = $0 }
        }
    }

    public func releaseMaintenanceFixtureReader() {
        let release = maintenanceFixtureRelease
        maintenanceFixtureRelease = nil
        release?.resume()
    }

    @Published public private(set) var syntheticRecoveryFailure: RestoreRecoveryError?

    public func showSyntheticRecoveryFailure(incomplete: Bool) {
        guard !permitsBackgroundServices, catalogueURL == nil, !transferQueue.isBusy else { return }
        let report = RestoreRecoveryError(
            outcome: incomplete ? .recoveryIncomplete : .restoredPreviousCatalogue,
            restoreFailure: "Synthetic installation failure — no files were changed.",
            recoveryFailure: incomplete ? "Synthetic rollback failure — presentation fixture only." : nil,
            recoveryURL: FileManager.default.temporaryDirectory.appending(path: "Synthetic Recovery/Retained catalogue archive.musiclibraryarchive")
        )
        recoveryReviewMessage = incomplete ? report.localizedDescription : nil
        syntheticRecoveryFailure = report
    }

    private var syntheticQueueRelease: CheckedContinuation<Void, Never>?

    /// Explicit test-only queue work: no publication, recovery or filesystem calls.
    public func beginSyntheticQueueActivity() async {
        guard !permitsBackgroundServices, catalogueURL == nil, !transferQueue.isBusy else { return }
        for kind in [LibraryTransferActivity.Kind.sharing, .archiveRestore, .databaseBackup] {
            Task {
                try await transferQueue.run(kind) {
                    await withCheckedContinuation { self.syntheticQueueRelease = $0 }
                }
            }
        }
        while transferActivity.waiting.count < 2 { await Task.yield() }
    }

    public func finishSyntheticQueueTask() {
        let release = syntheticQueueRelease
        syntheticQueueRelease = nil
        release?.resume()
    }
    #endif
    private var catalogueURL: URL?
    private var recoveryFixtureDirectory: URL?
    private var snapshotFixtureDestination: URL?
    private var failRecoveryFixtureInstallation = false
    private var failRecoveryFixtureRollback = false
    private var failRecoveryFixtureDatabaseCopy = false
    private var failRecoveryFixtureArtworkCopy = false
    enum RecoveryFixtureMoveFailure: Sendable { case database, artwork }
    private var recoveryFixtureMoveFailure: RecoveryFixtureMoveFailure?
    enum RecoveryFixtureRollbackFailure: Sendable { case afterDatabase, afterArtwork }
    private var recoveryFixtureRollbackFailure: RecoveryFixtureRollbackFailure?
    private var coverDownload: @Sendable (URLRequest) async throws -> (Data, URLResponse) = { request in
        try await URLSession.shared.data(for: request)
    }
    private let metadataLookupProvider: any MetadataLookupProviding
    private var reloadGeneration = 0
    private var searchGeneration = 0
    private var activeSearchTerm: String?
    private var permitsBackgroundServices = true
    private var albumSearch: @Sendable (MusicDatabase, String) async throws -> [Album] = { database, term in
        try await database.albums(matching: term)
    }

    public init(metadataLookupProvider: any MetadataLookupProviding = MusicBrainzMetadataProvider()) {
        self.metadataLookupProvider = metadataLookupProvider
        transferQueue.onChange = { [weak self] in self?.transferActivity = $0 }
        catalogueAdmission.onPhaseChange = { [weak self] in self?.catalogueMaintenancePhase = $0 }
    }

    /// Isolated fixture composition: never starts Application Support or resolves
    /// the user's snapshot destination. Production still uses `start()`.
    init(database: MusicDatabase,
         albumSearch: (@Sendable (MusicDatabase, String) async throws -> [Album])? = nil,
         metadataLookupProvider: any MetadataLookupProviding = MusicBrainzMetadataProvider(),
         managedArtworkStore: ManagedArtworkStore? = nil,
         coverDownload: (@Sendable (URLRequest) async throws -> (Data, URLResponse))? = nil) {
        self.database = database
        self.metadataLookupProvider = metadataLookupProvider
        transferQueue.onChange = { [weak self] in self?.transferActivity = $0 }
        catalogueAdmission.onPhaseChange = { [weak self] in self?.catalogueMaintenancePhase = $0 }
        if let albumSearch { self.albumSearch = albumSearch }
        self.managedArtworkStore = managedArtworkStore
        if let coverDownload { self.coverDownload = coverDownload }
        permitsBackgroundServices = false
        startGate.succeed()
        isReady = true
    }

    /// Internal integration composition, confined to a disposable temporary child.
    convenience init(recoveryFixtureDirectory directory: URL, failRecoveryInstallation: Bool = false, failRecoveryRollback: Bool = false, failRecoveryDatabaseCopy: Bool = false, failRecoveryArtworkCopy: Bool = false, failRecoveryMove: RecoveryFixtureMoveFailure? = nil, failRecoveryRollbackAt: RecoveryFixtureRollbackFailure? = nil, albumSearch: (@Sendable (MusicDatabase, String) async throws -> [Album])? = nil, sharesFixtureSnapshot: Bool = false) async throws {
        guard RegisteredPathSecurity.relativePath(of: directory, within: FileManager.default.temporaryDirectory)?.isEmpty == false else {
            throw DatabaseError.invalidOperation("Recovery fixtures require a temporary child directory.")
        }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appending(path: "MusicLibrary.sqlite")
        let database = try MusicDatabase(url: url)
        try await database.migrate()
        self.init(database: database, albumSearch: albumSearch)
        self.recoveryFixtureDirectory = directory
        if sharesFixtureSnapshot { snapshotFixtureDestination = directory.appending(path: "Shared") }
        self.failRecoveryFixtureInstallation = failRecoveryInstallation
        self.failRecoveryFixtureRollback = failRecoveryRollback
        self.failRecoveryFixtureDatabaseCopy = failRecoveryDatabaseCopy
        self.failRecoveryFixtureArtworkCopy = failRecoveryArtworkCopy
        self.recoveryFixtureMoveFailure = failRecoveryMove
        self.recoveryFixtureRollbackFailure = failRecoveryRollbackAt
        self.catalogueURL = url
        self.managedArtworkStore = .init(directory: directory.appending(path: "Artwork"))
        try await reload()
    }

    private func hasRecoveryFixtureAccess(to url: URL) -> Bool {
        guard let recoveryFixtureDirectory else { return false }
        return RegisteredPathSecurity.contains(url, within: recoveryFixtureDirectory)
    }

    private func checkRecoveryFixtureInstallation() throws {
        guard recoveryFixtureDirectory != nil, failRecoveryFixtureInstallation else { return }
        failRecoveryFixtureInstallation = false
        throw DatabaseError.invalidOperation("Injected recovery installation failure.")
    }

    private func checkRecoveryFixtureRollback() throws {
        guard recoveryFixtureDirectory != nil, failRecoveryFixtureRollback else { return }
        failRecoveryFixtureRollback = false
        throw DatabaseError.invalidOperation("Injected recovery rollback failure.")
    }

    private func checkRecoveryFixtureRollback(at point: RecoveryFixtureRollbackFailure) throws {
        guard recoveryFixtureDirectory != nil, recoveryFixtureRollbackFailure == point else { return }
        recoveryFixtureRollbackFailure = nil
        let step = point == .afterDatabase ? "database" : "artwork"
        throw DatabaseError.invalidOperation("Injected recovery rollback failure after \(step) restoration.")
    }

    private func takePartialCopyFixtureRoot() -> URL? {
        guard let recoveryFixtureDirectory, failRecoveryFixtureDatabaseCopy else { return nil }
        failRecoveryFixtureDatabaseCopy = false
        return recoveryFixtureDirectory
    }

    private func takeRecoveryFixtureMoveFailure() -> RecoveryFixtureMoveFailure? {
        guard recoveryFixtureDirectory != nil else { return nil }
        defer { recoveryFixtureMoveFailure = nil }
        return recoveryFixtureMoveFailure
    }

    nonisolated private static func moveRecoveryOriginal(from source: URL, to destination: URL, failureFixtureRoot: URL?) throws {
        if let root = failureFixtureRoot {
            guard RegisteredPathSecurity.contains(source, within: root), RegisteredPathSecurity.contains(destination, within: root) else {
                throw DatabaseError.invalidOperation("Move-failure fixtures require temporary fixture paths.")
            }
            throw DatabaseError.invalidOperation("Injected recovery original move failure.")
        }
        try FileManager.default.moveItem(at: source, to: destination)
    }

    nonisolated private static func copyRecoveryDatabase(from source: URL, to destination: URL, partialCopyFixtureRoot: URL?) throws {
        if let root = partialCopyFixtureRoot {
            guard RegisteredPathSecurity.contains(source, within: root), RegisteredPathSecurity.contains(destination, within: root) else {
                throw DatabaseError.invalidOperation("Partial-copy fixtures require temporary fixture paths.")
            }
            // Leave an actual truncated replacement at the destination, just as an
            // interrupted copy may do. Only internal temporary composition enables this.
            let handle = try FileHandle(forReadingFrom: source)
            defer { try? handle.close() }
            let prefix = try handle.read(upToCount: 128) ?? Data()
            try prefix.write(to: destination)
            throw DatabaseError.invalidOperation("Injected recovery database copy failure after 128 bytes.")
        }
        try FileManager.default.copyItem(at: source, to: destination)
    }

    private func takePartialArtworkCopyFixtureRoot() -> URL? {
        guard let recoveryFixtureDirectory, failRecoveryFixtureArtworkCopy else { return nil }
        failRecoveryFixtureArtworkCopy = false
        return recoveryFixtureDirectory
    }

    nonisolated private static func copyRecoveryArtwork(from source: URL, to destination: URL, partialCopyFixtureRoot: URL?) throws {
        if let root = partialCopyFixtureRoot {
            guard RegisteredPathSecurity.contains(source, within: root), RegisteredPathSecurity.contains(destination, within: root) else {
                throw DatabaseError.invalidOperation("Partial artwork-copy fixtures require temporary fixture paths.")
            }
            let files = try FileManager.default.contentsOfDirectory(at: source, includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey]).sorted { $0.path < $1.path }
            guard let first = files.first, RegisteredPathSecurity.contains(first, within: root),
                  try first.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile == true,
                  try first.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink != true else {
                throw DatabaseError.invalidOperation("Partial artwork-copy fixture requires an artwork file.")
            }
            let partialFile = destination.appending(path: first.lastPathComponent)
            guard RegisteredPathSecurity.contains(partialFile, within: root) else {
                throw DatabaseError.invalidOperation("Partial artwork-copy destination escaped the fixture.")
            }
            try FileManager.default.createDirectory(at: partialFile.deletingLastPathComponent(), withIntermediateDirectories: true)
            let handle = try FileHandle(forReadingFrom: first)
            defer { try? handle.close() }
            try (handle.read(upToCount: 128) ?? Data()).write(to: partialFile)
            throw DatabaseError.invalidOperation("Injected recovery artwork copy failure after a partial file.")
        }
        try FileManager.default.copyItem(at: source, to: destination)
    }

    private func validateRecoveryFixtureURL(_ url: URL) throws {
        if recoveryFixtureDirectory != nil && !hasRecoveryFixtureAccess(to: url) {
            throw DatabaseError.invalidOperation("Recovery fixture resource is outside its temporary directory.")
        }
    }

    public func start() async {
        guard startGate.begin() else { return }
        do {
            let directory = try applicationSupportDirectory()
            let catalogueURL = directory.appending(path: "MusicLibrary.sqlite")
            let database = try MusicDatabase(url: catalogueURL)
            try await database.migrate()
            self.database = database
            self.catalogueURL = catalogueURL
            self.managedArtworkStore = .init(directory: directory.appending(path: "Artwork"))
            loadSnapshotDestination()
            try await database.recoverInterruptedImportBatches()
            try await reload()
            try await refreshStorageRootAccess()
            isReady = true
            startGate.succeed()
        } catch {
            startGate.fail()
            errorMessage = error.localizedDescription
        }
    }

    /// Capture the database only after admission. Callers must await resource
    /// work and must not return the actor or start unowned workers from this scope.
    func withCatalogueUse<Value: Sendable>(using context: CatalogueAdmission.Context? = nil,
        _ operation: @MainActor (MusicDatabase, CatalogueAdmission.Context) async throws -> Value) async throws -> Value {
        try await catalogueAdmission.withOperation(using: context) { context in
            guard let database else { throw DatabaseError.notFound("Catalogue database") }
            return try await operation(database, context)
        }
    }

    private func validateInstallation(_ expectedID: UUID?) throws {
        if let expectedID, expectedID != catalogueInstallationID {
            throw DatabaseError.invalidOperation("The catalogue changed. Reopen this action and try again.")
        }
    }

    public func reload() async throws {
        try await catalogueAdmission.withOperation { context in try await self.reload(using: context) }
    }

    private func reload(using context: CatalogueAdmission.Context) async throws {
        try catalogueAdmission.validate(context)
        guard let database else { return }
        reloadGeneration += 1
        let generation = reloadGeneration
        async let loadedCatalogueAlbums = database.albums()
        async let loadedDeletedAlbums = database.deletedAlbums()
        async let loadedContributors = database.contributors()
        async let loadedLocations = database.locations()
        async let loadedBoxSets = database.boxSets()
        async let loadedBoxAlbumIDs = database.boxAlbumIDs()
        async let loadedDeletedBoxSets = database.deletedBoxSets()
        async let loadedStorageRoots = database.storageRoots()
        async let loadedLocalAlbumIDs = database.albumIDs(withAssetsIn: .localOnly)
        async let loadedPublishedAlbumIDs = database.albumIDs(withAssetsIn: .nasPublished)
        async let loadedAlbumFrontArtworkPaths = database.selectedFrontArtworkPaths()
        async let loadedBrowseSummaries = database.albumBrowseSummaries()
        async let loadedContributorRoles = database.contributorAlbumRoles()
        async let loadedReleaseIDs = database.musicBrainzReleaseIDs()
        async let loadedImportBatches = database.importBatches()
        async let loadedHealth = database.libraryHealthIssues()
        async let loadedPlaylists = database.playlists()
        async let loadedPlaylistContents = database.playlistContents()
        async let loadedTrackSummaries = database.trackBrowseSummaries()
        async let loadedDeletedPlaylists = database.deletedPlaylists()
        let nextCatalogueAlbums = try await loadedCatalogueAlbums
        let nextSummaries = try await loadedBrowseSummaries
        let nextReleaseIDs = try await loadedReleaseIDs
        let nextDeletedAlbums = try await loadedDeletedAlbums
        let nextContributors = try await loadedContributors
        let nextContributorRoles = try await loadedContributorRoles
        let nextLocations = try await loadedLocations
        let nextBoxSets = try await loadedBoxSets
        let nextBoxAlbumIDs = try await loadedBoxAlbumIDs
        let nextDeletedBoxSets = try await loadedDeletedBoxSets
        let nextRoots = try await loadedStorageRoots
        let nextLocalIDs = try await loadedLocalAlbumIDs
        let nextPublishedIDs = try await loadedPublishedAlbumIDs
        let nextArtwork = try await loadedAlbumFrontArtworkPaths
        let nextBatches = try await loadedImportBatches
        let nextHealth = try await loadedHealth
        let nextPlaylists = try await loadedPlaylists
        let nextPlaylistContents = try await loadedPlaylistContents
        let nextTrackSummaries = try await loadedTrackSummaries
        let nextDeletedPlaylists = try await loadedDeletedPlaylists
        let nextDuplicates = try await database.duplicateAssets()
        let nextRelinks = try await database.relinkProposals()
        let nextActivity = try await database.recentCatalogueActivity()
        let revision = try await database.currentRevision()
        guard generation == reloadGeneration, !Task.isCancelled else { return }
        catalogueAlbums = nextCatalogueAlbums
        albumBrowseSummaries = nextSummaries
        albumMusicBrainzReleaseIDs = nextReleaseIDs
        deletedAlbums = nextDeletedAlbums
        contributors = nextContributors
        contributorBrowseSummaries = ContributorBrowseSummary.index(contributors: nextContributors, albums: nextCatalogueAlbums, credits: nextContributorRoles)
        locations = nextLocations
        boxSets = nextBoxSets
        boxAlbumIDs = nextBoxAlbumIDs
        deletedBoxSets = nextDeletedBoxSets
        // A restored/replaced root must be measured again, even if its ID survives.
        storageRootLocalities = StorageRootLocalityProbe.retainUnchanged(storageRootLocalities, previousRoots: storageRoots, currentRoots: nextRoots)
        storageRoots = nextRoots
        localAlbumIDs = nextLocalIDs
        publishedAlbumIDs = nextPublishedIDs
        albumFrontArtworkPaths = nextArtwork
        importBatches = nextBatches
        libraryHealthIssues = nextHealth
        playlists = nextPlaylists
        playlistContents = nextPlaylistContents
        trackBrowseSummaries = nextTrackSummaries
        deletedPlaylists = nextDeletedPlaylists
        duplicateAssets = nextDuplicates
        relinkProposals = nextRelinks
        recentCatalogueActivity = nextActivity
        catalogueRevision = revision
        if publicationSchedule.observe(revision) { scheduleSnapshotPublication() }
        scheduleDailyMasterBackupIfNeeded(for: revision)
        // Searches cannot cancel a catalogue refresh or make it publish an older
        // query. Refresh the latest query against the newly loaded catalogue.
        try await search(activeSearchTerm ?? "", using: context)
    }

    public func search(_ term: String) async {
        guard !Task.isCancelled else { return }
        do {
            try await catalogueAdmission.withOperation { context in try await self.search(term, using: context) }
        } catch {
            guard !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    private func search(_ term: String, using context: CatalogueAdmission.Context) async throws {
        try catalogueAdmission.validate(context)
        guard !Task.isCancelled else { return }
        activeSearchTerm = term
        searchGeneration += 1
        let generation = searchGeneration
        if term.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            albums = catalogueAlbums
            return
        }
        guard let database else { return }
        do {
            let results = try await albumSearch(database, term)
            guard generation == searchGeneration, !Task.isCancelled else { return }
            albums = results
        } catch {
            guard generation == searchGeneration, !Task.isCancelled else { return }
            errorMessage = error.localizedDescription
        }
    }

    @discardableResult
    public func addAlbum(
        _ draft: NewAlbum,
        toBoxSet boxSetID: BoxSetID? = nil,
        contributors: [NewAlbumContributorCredit] = [],
        musicBrainzArtworkURL: URL? = nil,
        musicBrainzReleaseID: String? = nil,
        discs: [NewAlbumDisc] = [],
        expectedInstallationID: UUID? = nil
    ) async throws -> Album {
        try await withCatalogueUse { database, context in
            try validateInstallation(expectedInstallationID)
            let managedArtworkURL: URL?
            if let musicBrainzArtworkURL {
                var request = MusicNetworkRequestPolicy.request(url: musicBrainzArtworkURL)
                request.setValue("MusicLibrary/0.1 (+https://github.com/timetochilltoo/musiclibrary)", forHTTPHeaderField: "User-Agent")
                request.setValue("image/*", forHTTPHeaderField: "Accept")
                managedArtworkURL = try await downloadManagedMusicBrainzArtwork(using: request)
            } else {
                managedArtworkURL = nil
            }
            let album: Album
            do {
                album = try await database.createAlbum(
                    draft,
                    in: boxSetID,
                    contributors: contributors,
                    frontArtworkPath: managedArtworkURL?.path,
                    frontArtworkSource: "managed-musicbrainz-artwork",
                    musicBrainzReleaseID: musicBrainzReleaseID,
                    discs: discs
                )
            } catch {
                if let managedArtworkURL { try? FileManager.default.removeItem(at: managedArtworkURL) }
                throw error
            }
            // Creation has committed. A refresh failure must not invite a duplicate
            // retry of the same album; report it separately and return the saved ID.
            do { try await self.reload(using: context) } catch { presentError(error) }
            return album
        }
    }

    private func editCatalogue(_ edit: @MainActor (MusicDatabase) async throws -> Void) async throws {
        try await withCatalogueUse { database, context in
            try await edit(database)
            try await self.reload(using: context)
        }
    }

    public func updateAlbum(_ id: AlbumID, with draft: NewAlbum) async throws {
        try await editCatalogue { database in
            _ = try await database.updateAlbum(id, with: draft)
        }
    }

    public func boxMembers(of boxSetID: BoxSetID) async throws -> [BoxSetMembership] {
        try await withCatalogueUse { database, _ in
            try await database.boxMembers(of: boxSetID)
        }
    }

    public func boxPlacement(for albumID: AlbumID) async throws -> AlbumBoxPlacement? {
        try await withCatalogueUse { database, _ in
            try await database.boxPlacement(for: albumID)
        }
    }

    public func moveAlbum(_ albumID: AlbumID, to boxSetID: BoxSetID) async throws {
        try await editCatalogue { database in
            try await database.moveAlbum(albumID, to: boxSetID)
        }
    }

    public func removeAlbum(_ albumID: AlbumID, from boxSetID: BoxSetID, assigning locationID: PhysicalLocationID?, locationUnknown: Bool) async throws {
        try await editCatalogue { database in
            try await database.removeAlbum(albumID, from: boxSetID, assigning: locationID, locationUnknown: locationUnknown)
        }
    }

    public func reorderAlbum(_ albumID: AlbumID, in boxSetID: BoxSetID, to position: Int) async throws {
        try await editCatalogue { database in
            try await database.reorderAlbum(albumID, in: boxSetID, to: position)
        }
    }

    public func reorderAlbum(_ albumID: AlbumID, in boxSetID: BoxSetID, adjacentTo neighborID: AlbumID, expectedAlbumIDs: [AlbumID]) async throws {
        try await editCatalogue { database in
            try await database.reorderAlbum(albumID, in: boxSetID, adjacentTo: neighborID, expectedAlbumIDs: expectedAlbumIDs)
        }
    }

    public func discs(albumID: AlbumID) async throws -> [Disc] {
        try await withCatalogueUse { database, _ in try await database.discs(albumID: albumID) }
    }
    public func tracks(discID: DiscID) async throws -> [Track] {
        try await withCatalogueUse { database, _ in try await database.tracks(discID: discID) }
    }
    public func playbackAlbumIDs(trackIDs: [TrackID]) async throws -> [TrackID: AlbumID] {
        try await withCatalogueUse { database, _ in
            try await database.playbackAlbumIDs(trackIDs: trackIDs)
        }
    }
    public func albumContributors(albumID: AlbumID) async throws -> [ContributorCredit] {
        try await withCatalogueUse { database, _ in try await database.albumContributors(albumID: albumID) }
    }
    public func albums(creditedTo contributorID: ContributorID) async throws -> [Album] {
        try await withCatalogueUse { database, _ in try await database.albums(creditedTo: contributorID) }
    }
    public func trackContributors(trackID: TrackID) async throws -> [ContributorCredit] {
        try await withCatalogueUse { database, _ in try await database.trackContributors(trackID: trackID) }
    }
    public func albumAliases(albumID: AlbumID) async throws -> [AlbumAlias] {
        try await withCatalogueUse { database, _ in try await database.albumAliases(albumID: albumID) }
    }
    public func albumArtwork(albumID: AlbumID) async throws -> [Artwork] {
        try await withCatalogueUse { database, _ in try await database.albumArtwork(albumID: albumID) }
    }
    public func addDisc(albumID: AlbumID, title: String?) async throws {
        try await editCatalogue { database in
            _ = try await database.createDisc(albumID: albumID, title: title)
        }
    }
    public func softDeleteEmptyBoxSet(_ id: BoxSetID) async throws {
        try await editCatalogue { database in
            try await database.softDeleteEmptyBoxSet(id)
        }
    }
    public func restoreBoxSet(_ id: BoxSetID) async throws {
        try await editCatalogue { database in
            try await database.restoreBoxSet(id)
        }
    }
    public func reorderDisc(_ discID: DiscID, in albumID: AlbumID, to number: Int) async throws {
        try await editCatalogue { database in
            try await database.reorderDisc(discID, in: albumID, to: number)
        }
    }
    public func deleteDisc(_ discID: DiscID) async throws {
        try await editCatalogue { database in
            try await database.deleteDisc(discID)
        }
    }
    public func addTrack(discID: DiscID, draft: NewTrack) async throws {
        try await editCatalogue { database in
            _ = try await database.createTrack(discID: discID, draft: draft)
        }
    }
    public func updateTrack(_ trackID: TrackID, draft: NewTrack) async throws {
        try await editCatalogue { database in
            _ = try await database.updateTrack(trackID, with: draft)
        }
    }
    public func deleteTrack(_ trackID: TrackID) async throws {
        try await editCatalogue { database in
            try await database.deleteTrack(trackID)
        }
    }
    public func addAlbumAlias(albumID: AlbumID, name: String, kind: AlbumAliasKind, locale: String?) async throws {
        try await editCatalogue { database in
            _ = try await database.addAlbumAlias(albumID: albumID, name: name, kind: kind, locale: locale)
        }
    }
    public func deleteAlbumAlias(_ aliasID: UUID) async throws {
        try await editCatalogue { database in
            try await database.deleteAlbumAlias(aliasID)
        }
    }
    public func restoreAlbum(_ id: AlbumID) async throws {
        try await editCatalogue { database in
            try await database.restoreAlbum(id)
        }
    }
    public func addAlbumContributor(albumID: AlbumID, name: String, role: ContributorRole, creditedName: String?) async throws {
        try await editCatalogue { database in
            let contributor = try await database.createContributor(.init(name: name))
            try await database.addAlbumContributor(contributor.id, to: albumID, role: role, creditedName: creditedName)
        }
    }
    public func addTrackContributor(trackID: TrackID, name: String, role: ContributorRole, creditedName: String?) async throws {
        try await editCatalogue { database in
            let contributor = try await database.createContributor(.init(name: name))
            try await database.addTrackContributor(contributor.id, to: trackID, role: role, creditedName: creditedName)
        }
    }
    public func deleteAlbumContributor(_ credit: ContributorCredit, from albumID: AlbumID) async throws {
        try await editCatalogue { database in
            try await database.deleteAlbumContributor(credit.contributor.id, from: albumID, role: credit.role, position: credit.position)
        }
    }
    public func deleteTrackContributor(_ credit: ContributorCredit, from trackID: TrackID) async throws {
        try await editCatalogue { database in
            try await database.deleteTrackContributor(credit.contributor.id, from: trackID, role: credit.role, position: credit.position)
        }
    }
    public func updateAlbumContributorCredit(_ credit: ContributorCredit, in albumID: AlbumID, creditedName: String?, newRole: ContributorRole? = nil) async throws {
        try await editCatalogue { database in
            try await database.updateAlbumContributorCredit(credit.contributor.id, in: albumID, role: credit.role, position: credit.position, creditedName: creditedName, newRole: newRole)
        }
    }
    public func updateTrackContributorCredit(_ credit: ContributorCredit, in trackID: TrackID, creditedName: String?, newRole: ContributorRole? = nil) async throws {
        try await editCatalogue { database in
            try await database.updateTrackContributorCredit(credit.contributor.id, in: trackID, role: credit.role, position: credit.position, creditedName: creditedName, newRole: newRole)
        }
    }
    public func updateContributor(_ contributorID: ContributorID, draft: NewContributor) async throws {
        try await editCatalogue { database in
            _ = try await database.updateContributor(contributorID, with: draft)
        }
    }
    public func addAlbumArtwork(albumID: AlbumID, from sourceURL: URL, role: ArtworkRole, expectedInstallationID: UUID? = nil) async throws {
        try await withCatalogueUse { database, context in
            try validateInstallation(expectedInstallationID)
            guard let managedArtworkStore else { throw DatabaseError.notFound("Catalogue database") }
            let accessed = sourceURL.startAccessingSecurityScopedResource()
            defer { if accessed { sourceURL.stopAccessingSecurityScopedResource() } }
            guard accessed else { throw DatabaseError.invalidOperation("Permission to access the selected artwork was not available.") }
            let managedURL = try managedArtworkStore.importArtwork(from: sourceURL)
            do {
                _ = try await database.addAlbumArtwork(albumID: albumID, localPath: managedURL.path, role: role, source: "managed-user-selected")
            } catch {
                try? FileManager.default.removeItem(at: managedURL)
                throw error
            }
            try await self.reload(using: context)
        }
    }

    /// Returns whether the artwork path is already inside the managed artwork
    /// directory. This is intentionally synchronous so Album Detail can hide
    /// the migration action for records that are already portable.
    public func isManagedArtwork(_ artwork: Artwork) -> Bool {
        guard let path = artwork.localPath, let managedArtworkStore else { return false }
        return managedArtworkStore.contains(URL(fileURLWithPath: path))
    }

    /// Copies a legacy artwork path into managed storage, then updates the
    /// catalogue row. The source file is never modified or deleted. If the
    /// catalogue update fails, the newly copied managed file is removed so the
    /// database and filesystem do not drift apart.
    public func migrateArtworkToManagedStorage(_ artwork: Artwork) async throws {
        try await withCatalogueUse { database, context in
            guard let managedArtworkStore else { throw DatabaseError.notFound("Managed artwork storage") }
            guard let rawPath = artwork.localPath?.trimmingCharacters(in: .whitespacesAndNewlines), !rawPath.isEmpty else {
                throw DatabaseError.invalidOperation("This artwork has no local file to migrate.")
            }
            let sourceURL = URL(fileURLWithPath: rawPath)
            guard FileManager.default.fileExists(atPath: sourceURL.path) else {
                throw DatabaseError.invalidOperation("The legacy artwork file is no longer available.")
            }
            guard !managedArtworkStore.contains(sourceURL) else { return }

            let accessed = sourceURL.startAccessingSecurityScopedResource()
            defer { if accessed { sourceURL.stopAccessingSecurityScopedResource() } }
            guard accessed else { throw DatabaseError.invalidOperation("Permission to access the legacy artwork was not available.") }
            let managedURL = try managedArtworkStore.importArtwork(from: sourceURL)
            do {
                _ = try await database.migrateAlbumArtwork(artwork.id, to: managedURL.path, source: "managed-migrated")
            } catch {
                try? FileManager.default.removeItem(at: managedURL)
                throw error
            }
            try await self.reload(using: context)
        }
    }

    public func addStorageRoot(url: URL, expectedInstallationID: UUID? = nil) async throws {
        try await withCatalogueUse { database, context in
            try validateInstallation(expectedInstallationID)
            let bookmarkData = try makeSecurityScopedBookmark(for: url)
            let values = try? url.resourceValues(forKeys: [.volumeUUIDStringKey])
            let scope: StorageRootScope = url.path.hasPrefix("/Volumes/") ? .nasPublished : .localOnly
            _ = try await database.createStorageRoot(.init(displayName: url.lastPathComponent, lastKnownPath: url.path, bookmarkData: bookmarkData, volumeIdentifier: values?.volumeUUIDString, status: .available, scope: scope))
            try await self.reload(using: context)
            try await self.refreshStorageRootAccess(using: database, context: context)
        }
    }

    public func renameStorageRoot(_ id: StorageRootID, to displayName: String) async throws {
        try await editCatalogue { database in
            try await database.renameStorageRoot(id, to: displayName)
        }
    }

    public func folderRecoveryManifest(rootID: StorageRootID) async throws -> FolderRecoveryManifest {
        try await withCatalogueUse { database, _ in
            try await database.folderRecoveryManifest(rootID: rootID)
        }
    }

    public func renewStorageRootAccess(_ id: StorageRootID, selecting url: URL, expectedInstallationID: UUID? = nil) async throws {
        try await withCatalogueUse { database, context in
            try validateInstallation(expectedInstallationID)
            guard let root = try await database.storageRoots().first(where: { $0.id == id }) else {
                throw DatabaseError.notFound("Storage root")
            }
            try StorageRootAccessRenewal.validatePath(url, for: root)
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard accessed else { throw DatabaseError.invalidOperation("Permission to access the selected folder was not available.") }
            let values = try url.resourceValues(forKeys: [.isDirectoryKey, .volumeUUIDStringKey])
            guard values.isDirectory == true else { throw DatabaseError.invalidOperation("Choose the registered music folder, not a file.") }
            try StorageRootAccessRenewal.validateVolume(values.volumeUUIDString, for: root)
            let bookmark = try url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil)
            try await database.renewStorageRootBookmark(id, expectedPath: root.lastKnownPath, bookmarkData: bookmark)
            storageRootLocalities.removeValue(forKey: id)
            try await self.reload(using: context)
        }
    }

    public func updateStorageRootScope(_ id: StorageRootID, to scope: StorageRootScope) async throws {
        try await editCatalogue { database in
            try await database.updateStorageRootScope(id, to: scope)
        }
    }

    public func deleteStorageRoot(_ id: StorageRootID) async throws {
        try await editCatalogue { database in
            try await database.deleteStorageRoot(id)
            storageRootLocalities.removeValue(forKey: id)
        }
    }

    public func refreshStorageRootAccess() async throws {
        try await withCatalogueUse { database, context in
            try await self.refreshStorageRootAccess(using: database, context: context)
        }
    }

    private func refreshStorageRootAccess(using database: MusicDatabase, context: CatalogueAdmission.Context) async throws {
        var didUpdateRoot = false
        var measuredLocalities: [StorageRootID: StorageRootLocality] = [:]
        for root in storageRoots {
            let state = resolveSecurityScopedBookmark(root, measureLocality: true)
            measuredLocalities[root.id] = state.locality
            if root.status != state.status || root.bookmarkNeedsRefresh != state.bookmarkNeedsRefresh || state.refreshedBookmarkData != nil || (state.status == .available && root.lastKnownPath != state.url?.path) {
                try await database.updateStorageRootAccess(root.id, status: state.status, lastKnownPath: state.url?.path, bookmarkData: state.refreshedBookmarkData, bookmarkNeedsRefresh: state.bookmarkNeedsRefresh)
                didUpdateRoot = true
            }
        }
        if didUpdateRoot { try await reload(using: context) }
        storageRootLocalities = measuredLocalities
    }

    public func recheckLibraryHealth() async throws {
        try await withCatalogueUse { database, context in
            try await self.refreshStorageRootAccess(using: database, context: context)
            try await self.refreshAvailableAssetStatuses(using: database)
            try await self.reload(using: context)
        }
    }
    public func applyRelinkProposal(_ id: UUID, expectedInstallationID: UUID? = nil) async throws {
        try await withCatalogueUse { database, context in
            try validateInstallation(expectedInstallationID)
            guard let proposal = relinkProposals.first(where: { $0.id == id }) else { throw DatabaseError.notFound("Relink proposal") }
            try await self.refreshStorageRootAccess(using: database, context: context)
            let rootID = try await database.storageRootID(for: proposal.assetID)
            guard let root = storageRoots.first(where: { $0.id == rootID }) else { throw DatabaseError.notFound("Storage root for digital asset") }
            let resolved = resolveSecurityScopedBookmark(root)
            guard resolved.status == .available, let rootURL = resolved.url else { throw DatabaseError.invalidOperation("The replacement file cannot be verified because its music folder is unavailable.") }
            let accessed = rootURL.startAccessingSecurityScopedResource()
            defer { if accessed { rootURL.stopAccessingSecurityScopedResource() } }
            guard accessed else { throw DatabaseError.invalidOperation("Permission to verify the replacement file was not available.") }
            let replacementURL = rootURL.appending(path: proposal.proposedPath)
            let values = try replacementURL.resourceValues(forKeys: [.isDirectoryKey, .contentTypeKey, .isRegularFileKey])
            let isDSF = replacementURL.pathExtension.caseInsensitiveCompare("dsf") == .orderedSame
            guard values.isRegularFile == true, values.isDirectory != true, isDSF || values.contentType?.conforms(to: .audio) == true else {
                throw DatabaseError.invalidOperation("The proposed replacement file is no longer an available audio file. Its catalogue path was left unchanged.")
            }
            try await database.applyRelinkProposal(id)
            try await self.refreshAvailableAssetStatuses(using: database)
            try await self.reload(using: context)
        }
    }
    public func discardRelinkProposal(_ id: UUID) async throws {
        try await editCatalogue { database in
            try await database.discardRelinkProposal(id)
        }
    }

    public func importCandidates(batchID: ImportBatchID) async throws -> [ImportCandidate] {
        try await withCatalogueUse { database, _ in
            try await database.importCandidates(batchID: batchID)
        }
    }

    public func unregisteredImportCandidates(batchID: ImportBatchID) async throws -> [ImportCandidate] {
        try await withCatalogueUse { database, _ in
            try await database.unregisteredImportCandidates(batchID: batchID)
        }
    }

    public func importReleaseProposals(batchID: ImportBatchID) async throws -> [ImportReleaseProposal] {
        try await withCatalogueUse { database, _ in
            try await database.importReleaseProposals(batchID: batchID)
        }
    }

    public func missingAssetReviews(batchID: ImportBatchID) async throws -> [MissingAssetReview] {
        try await withCatalogueUse { database, _ in
            try await database.missingAssetReviews(batchID: batchID)
        }
    }

    public func confirmAssetMissing(_ assetID: DigitalAssetID, in batchID: ImportBatchID) async throws {
        try await editCatalogue { database in
            try await database.confirmAssetMissing(assetID, in: batchID)
        }
    }

    public func removeMissingAssetReference(_ assetID: DigitalAssetID, in batchID: ImportBatchID) async throws {
        try await editCatalogue { database in
            try await database.removeMissingAssetReference(assetID, in: batchID)
        }
    }

    /// Records a user-selected replacement under the asset's existing music root.
    /// The catalogue path remains unchanged until the stored proposal is explicitly
    /// applied from Settings.
    public func proposeRelink(assetID: DigitalAssetID, replacementURL: URL, expectedInstallationID: UUID? = nil) async throws {
        try await withCatalogueUse { database, context in
            try validateInstallation(expectedInstallationID)
            try await self.refreshStorageRootAccess(using: database, context: context)
            let rootID = try await database.storageRootID(for: assetID)
            guard let root = storageRoots.first(where: { $0.id == rootID }) else { throw DatabaseError.notFound("Storage root for digital asset") }
            let resolved = resolveSecurityScopedBookmark(root)
            guard resolved.status == .available, let rootURL = resolved.url else { throw DatabaseError.invalidOperation("The registered music folder is not currently available.") }

            let selectedURL = replacementURL.standardizedFileURL
            let rootAccessed = rootURL.startAccessingSecurityScopedResource()
            let selectionAccessed = selectedURL.startAccessingSecurityScopedResource()
            defer {
                if selectionAccessed { selectedURL.stopAccessingSecurityScopedResource() }
                if rootAccessed { rootURL.stopAccessingSecurityScopedResource() }
            }
            guard rootAccessed || selectionAccessed else { throw DatabaseError.invalidOperation("Permission to access the selected replacement file was not available.") }

            guard let relativePath = RegisteredPathSecurity.relativePath(of: selectedURL, within: rootURL), !relativePath.isEmpty else { throw DatabaseError.invalidOperation("Choose a replacement file inside the same registered music folder.") }
            let values = try selectedURL.resourceValues(forKeys: [.isDirectoryKey, .contentTypeKey, .isRegularFileKey])
            guard values.isRegularFile == true, values.isDirectory != true else { throw DatabaseError.invalidOperation("Choose an audio file, not a folder.") }
            let isDSF = selectedURL.pathExtension.caseInsensitiveCompare("dsf") == .orderedSame
            guard isDSF || values.contentType?.conforms(to: .audio) == true else { throw DatabaseError.invalidOperation("Choose a supported audio file.") }

            _ = try await database.proposeRelink(assetID: assetID, proposedRelativePath: relativePath)
            try await self.reload(using: context)
        }
    }

    public func analyzeImportBatch(_ batchID: ImportBatchID) async throws {
        try await withCatalogueUse { database, context in
            try await self.refreshStorageRootAccess(using: database, context: context)
            guard let batch = importBatches.first(where: { $0.id == batchID }), let rootID = batch.storageRootID, let root = storageRoots.first(where: { $0.id == rootID }) else { throw DatabaseError.notFound("Storage root for import batch") }
            let resolved = resolveSecurityScopedBookmark(root)
            guard resolved.status == .available, let rootURL = resolved.url else { throw DatabaseError.invalidOperation("The source storage root is not available.") }
            let accessed = rootURL.startAccessingSecurityScopedResource()
            defer { if accessed { rootURL.stopAccessingSecurityScopedResource() } }
            guard accessed else { throw DatabaseError.invalidOperation("Permission to access the source storage root was not available.") }
            // A rescan is primarily a health/reconciliation operation. Metadata review
            // should be reserved for newly discovered paths, otherwise a normal rescan
            // would repeatedly propose albums that are already in the catalogue.
            let candidates = try await database.unregisteredImportCandidates(batchID: batchID)
            guard !candidates.isEmpty else { return }
            let extractor = EmbeddedMetadataExtractor()
            for candidate in candidates where candidate.status != .failed {
                guard let payload = candidate.payload else { continue }
                let extracted = await extractor.extract(url: rootURL.appending(path: payload.relativePath), relativePath: payload.relativePath)
                let metadata = payload.applyingCue(to: extracted)
                try await database.saveEmbeddedMetadata(metadata, for: candidate.id)
            }
            let extracted = try await database.unregisteredImportCandidates(batchID: batchID)
            try await database.rebuildImportReleaseProposals(batchID: batchID, drafts: MetadataProposalGrouper().group(candidates: extracted))
        }
    }

    public func setImportReleaseProposal(_ id: UUID, status: ImportProposalStatus) async throws {
        try await withCatalogueUse { database, _ in
            try await database.updateImportReleaseProposal(id, status: status)
        }
    }

    public func confirmImportReleaseProposal(_ id: UUID) async throws -> AlbumID {
        try await withCatalogueUse { database, context in
            let albumID = try await database.confirmImportReleaseProposal(id)
            if try await database.albumArtwork(albumID: albumID).isEmpty,
               let selectedArtwork = try await database.externalMetadataSelection(importProposalID: id)?.artworkLocalPath,
               FileManager.default.fileExists(atPath: selectedArtwork) {
                _ = try? await database.addAlbumArtwork(albumID: albumID, localPath: selectedArtwork, role: .front, source: "managed-musicbrainz-artwork")
            } else if try await database.albumArtwork(albumID: albumID).isEmpty,
                      let artworkURL = try await importedFolderArtwork(for: id, using: database),
                      let managedArtworkStore {
                // Artwork is copied into managed storage; the NAS source stays untouched.
                if let managedURL = try? managedArtworkStore.importArtwork(from: artworkURL) {
                    _ = try? await database.addAlbumArtwork(albumID: albumID, localPath: managedURL.path, role: .front, source: "managed-imported-folder-artwork")
                }
            }
            try await self.reload(using: context)
            return albumID
        }
    }

    public func importAttachmentPreview(proposalID: UUID, albumID: AlbumID) async throws -> ImportAttachmentPreview {
        try await withCatalogueUse { database, _ in
            try await database.importAttachmentPreview(proposalID: proposalID, albumID: albumID)
        }
    }

    public func attachImportReleaseProposal(
        _ proposalID: UUID, to albumID: AlbumID, expectedInstallationID: UUID? = nil
    ) async throws -> AlbumID {
        try await withCatalogueUse { database, context in
            if let expectedInstallationID, expectedInstallationID != catalogueInstallationID {
                throw DatabaseError.invalidOperation("The catalogue changed. Reopen the attachment review before linking files.")
            }
            let attachedAlbumID = try await database.attachImportReleaseProposal(proposalID, to: albumID)
            try await self.reload(using: context)
            return attachedAlbumID
        }
    }

    private func importedFolderArtwork(for proposalID: UUID, using database: MusicDatabase) async throws -> URL? {
        for batch in importBatches {
            let proposals = try await database.importReleaseProposals(batchID: batch.id)
            guard proposals.contains(where: { $0.id == proposalID }),
                  let rootID = batch.storageRootID,
                  let root = storageRoots.first(where: { $0.id == rootID })
            else { continue }
            let resolved = resolveSecurityScopedBookmark(root)
            guard resolved.status == .available, let rootURL = resolved.url else { return nil }
            let accessed = rootURL.startAccessingSecurityScopedResource()
            defer { if accessed { rootURL.stopAccessingSecurityScopedResource() } }
            guard accessed else { return nil }
            let candidates = try await database.importCandidates(batchID: batch.id)
            let folders = candidates
                .filter { $0.proposalID == proposalID }
                .compactMap { $0.payload?.relativePath }
                .map { rootURL.appending(path: $0).deletingLastPathComponent() }
            for folder in folders {
                if let artwork = folderArtwork(in: folder) { return artwork }
            }
            return nil
        }
        return nil
    }

    private func folderArtwork(in folder: URL) -> URL? {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .isHiddenKey, .contentTypeKey]
        guard let files = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles]) else { return nil }
        let images = files.filter { url in
            guard let values = try? url.resourceValues(forKeys: keys), values.isDirectory != true else { return false }
            return values.contentType?.conforms(to: .image) == true
                || ["jpg", "jpeg", "png", "heic", "webp"].contains(url.pathExtension.lowercased())
        }
        let preferredNames = ["cover", "folder", "front", "albumart", "album art"]
        return images.sorted { lhs, rhs in
            let left = preferredNames.firstIndex(of: lhs.deletingPathExtension().lastPathComponent.lowercased()) ?? preferredNames.count
            let right = preferredNames.firstIndex(of: rhs.deletingPathExtension().lastPathComponent.lowercased()) ?? preferredNames.count
            return left == right ? lhs.lastPathComponent.localizedStandardCompare(rhs.lastPathComponent) == .orderedAscending : left < right
        }.first
    }

    public func searchMusicBrainz(title: String, artist: String?) async throws -> [ExternalReleasePreview] {
        try await metadataLookupProvider.searchRelease(title: title, artist: artist)
    }

    public func lookupMusicBrainz(_ lookup: MusicBrainzReleaseLookup) async throws -> [ExternalReleasePreview] {
        try await metadataLookupProvider.lookupRelease(lookup)
    }

    private func downloadManagedMusicBrainzArtwork(using request: URLRequest) async throws -> URL {
        guard let managedArtworkStore else { throw DatabaseError.notFound("Managed artwork storage") }
        let (data, response) = try await coverDownload(request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode), !data.isEmpty else {
            throw DatabaseError.invalidOperation("MusicBrainz did not provide a usable front-cover image for this release.")
        }

        let temporaryURL = FileManager.default.temporaryDirectory.appending(path: "musicbrainz-cover-\(UUID().uuidString).jpg")
        defer { try? FileManager.default.removeItem(at: temporaryURL) }
        try data.write(to: temporaryURL, options: .atomic)
        return try managedArtworkStore.importArtwork(from: temporaryURL)
    }

    public func importProposalPreview(_ proposal: ImportReleaseProposal) async throws -> ImportProposalPreview {
        try await withCatalogueUse { database, _ in
            let candidates = try await database.importCandidates(batchID: proposal.batchID)
                .filter { $0.proposalID == proposal.id }
                .sorted {
                    let lhs = $0.metadata?.discNumber ?? 1; let rhs = $1.metadata?.discNumber ?? 1
                    if lhs != rhs { return lhs < rhs }
                    let left = $0.metadata?.trackNumber ?? Int.max; let right = $1.metadata?.trackNumber ?? Int.max
                    if left != right { return left < right }
                    return ($0.payload?.fileName ?? "").localizedStandardCompare($1.payload?.fileName ?? "") == .orderedAscending
                }
            let titles = candidates.compactMap { candidate -> String? in
                if let title = candidate.metadata?.title?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty { return title }
                return candidate.payload?.fileName
            }
            return .init(trackTitles: titles, artworkURL: try await importedFolderArtwork(for: proposal.id, using: database))
        }
    }

    public func musicBrainzReleaseDetails(id: String) async throws -> ExternalReleasePreview {
        try await metadataLookupProvider.releaseDetails(id: id)
    }

    public func saveMusicBrainzSelection(_ result: ExternalReleasePreview, for proposalID: UUID, expectedInstallationID: UUID? = nil) async throws {
        try await withCatalogueUse { database, _ in
            try validateInstallation(expectedInstallationID)
            try await database.saveExternalMetadataSelection(importProposalID: proposalID, provider: "musicbrainz", externalID: result.id, title: result.title, artist: result.artist, discCount: result.mediaCount, countryCode: result.countryCode, catalogueNumber: result.catalogueNumber, releaseDate: result.releaseDate, trackTitles: result.trackTitles)
        }
    }

    public func externalMetadataSelection(for proposalID: UUID) async throws -> ExternalMetadataSelection? {
        try await withCatalogueUse { database, _ in
            try await database.externalMetadataSelection(importProposalID: proposalID)
        }
    }

    public func applyExternalMetadataSelection(_ selection: ExternalMetadataSelection, fields: ExternalMetadataFieldSelection, expectedInstallationID: UUID? = nil) async throws {
        try await withCatalogueUse { database, context in
            try validateInstallation(expectedInstallationID)
            var managedArtworkPath: String?
            if fields.frontArtwork {
                guard let artworkURL = URL(string: "https://coverartarchive.org/release/\(selection.externalID)/front") else {
                    throw DatabaseError.notFound("Managed artwork storage")
                }
                let managedURL = try await downloadManagedMusicBrainzArtwork(using: MusicNetworkRequestPolicy.request(url: artworkURL))
                do {
                    try await database.setExternalMetadataArtworkPath(managedURL.path, for: selection.id)
                    managedArtworkPath = managedURL.path
                } catch {
                    try? FileManager.default.removeItem(at: managedURL)
                    throw error
                }
            }
            try await database.applyExternalMetadataSelection(selection, fields: fields)
            if let managedArtworkPath, let albumID = try await database.createdAlbumID(forImportProposal: selection.importProposalID) {
                // If catalogue records already exist, make the explicitly accepted cover visible now.
                _ = try await database.addAlbumArtwork(albumID: albumID, localPath: managedArtworkPath, role: .front, source: "managed-musicbrainz-artwork")
                try await self.reload(using: context)
            }
        }
    }

    public func availableTrackIDs(albumID: AlbumID) async throws -> Set<TrackID> {
        try await withCatalogueUse { database, _ in
            try await database.availableTrackIDs(albumID: albumID)
        }
    }

    public func playbackURL(for trackID: TrackID) async throws -> (url: URL, title: String, cueStartMilliseconds: Int?, cueEndMilliseconds: Int?) {
        try await withCatalogueUse { database, context in
            try await self.playbackURL(for: trackID, using: database, context: context)
        }
    }

    private func playbackURL(for trackID: TrackID, using database: MusicDatabase, context: CatalogueAdmission.Context) async throws -> (url: URL, title: String, cueStartMilliseconds: Int?, cueEndMilliseconds: Int?) {
        try await refreshStorageRootAccess(using: database, context: context)
        guard let asset = try await database.playbackAsset(trackID: trackID) else { throw DatabaseError.notFound("Playable asset") }
        return try playbackURL(for: asset)
    }

    private func playbackURL(for asset: PlaybackAssetReference) throws -> (url: URL, title: String, cueStartMilliseconds: Int?, cueEndMilliseconds: Int?) {
        guard asset.availability == .available else { throw DatabaseError.invalidOperation("This asset is not currently available.") }
        guard let root = storageRoots.first(where: { $0.id == asset.storageRootID }) else { throw DatabaseError.notFound("Storage root") }
        let resolved = resolveSecurityScopedBookmark(root)
        guard resolved.status == .available, let rootURL = resolved.url else { throw DatabaseError.invalidOperation("The asset's storage root is unavailable.") }
        let url = rootURL.appending(path: asset.relativePath)
        guard FileManager.default.fileExists(atPath: url.path) else { throw DatabaseError.invalidOperation("The audio file is missing. Its catalogue record was left unchanged.") }
        return (url, asset.title, asset.cueStartMilliseconds, asset.cueEndMilliseconds)
    }

    public func playbackURLs(discID: DiscID) async throws -> [(url: URL, trackID: TrackID, title: String, cueStartMilliseconds: Int?, cueEndMilliseconds: Int?)] {
        try await withCatalogueUse { database, context in
            try await self.refreshStorageRootAccess(using: database, context: context)
            let discTracks = try await database.tracks(discID: discID)
            var results: [(url: URL, trackID: TrackID, title: String, cueStartMilliseconds: Int?, cueEndMilliseconds: Int?)] = []
            for track in discTracks {
                guard let asset = try await database.playbackAsset(trackID: track.id) else { throw DatabaseError.notFound("Playable asset") }
                let resolved = try self.playbackURL(for: asset)
                results.append((resolved.url, track.id, resolved.title, resolved.cueStartMilliseconds, resolved.cueEndMilliseconds))
            }
            return results
        }
    }
    public func playbackURLs(playlistID: PlaylistID) async throws -> [(url: URL, trackID: TrackID, title: String, cueStartMilliseconds: Int?, cueEndMilliseconds: Int?)] {
        try await playlistPlaybackPlan(playlistID: playlistID).items
    }
    public func playlistPlaybackPlan(playlistID: PlaylistID, selectedItemID: UUID? = nil) async throws -> PlaylistPlaybackPlan {
        try await withCatalogueUse { database, context in
            try await self.refreshStorageRootAccess(using: database, context: context)
            guard try await database.playlists().contains(where: { $0.id == playlistID }) else { throw DatabaseError.notFound("Active playlist") }
            var results: [PlaylistPlaybackPlan.Entry] = []
            for item in try await database.playlistItems(playlistID: playlistID) {
                if let asset = try? await database.playbackAsset(trackID: item.trackID), let resolved = try? self.playbackURL(for: asset) {
                    results.append((item.id, (resolved.url, item.trackID, resolved.title, resolved.cueStartMilliseconds, resolved.cueEndMilliseconds)))
                }
            }
            return try .init(entries: results, selectedItemID: selectedItemID)
        }
    }
    public func playbackURLs(trackIDs: [TrackID]) async -> [(url: URL, trackID: TrackID, title: String, cueStartMilliseconds: Int?, cueEndMilliseconds: Int?)] {
        (try? await withCatalogueUse { database, context in
            try? await self.refreshStorageRootAccess(using: database, context: context)
            var results: [(url: URL, trackID: TrackID, title: String, cueStartMilliseconds: Int?, cueEndMilliseconds: Int?)] = []
            for trackID in trackIDs {
                if let asset = try? await database.playbackAsset(trackID: trackID), let resolved = try? self.playbackURL(for: asset) {
                    results.append((resolved.url, trackID, resolved.title, resolved.cueStartMilliseconds, resolved.cueEndMilliseconds))
                }
            }
            return results
        }) ?? []
    }
    public func playlistItems(_ id: PlaylistID) async throws -> [PlaylistItem] {
        try await withCatalogueUse { database, _ in
            try await database.playlistItems(playlistID: id)
        }
    }
    public func addPlaylist(name: String) async throws {
        try await editCatalogue { database in
            _ = try await database.createPlaylist(name: name)
        }
    }
    public func renamePlaylist(_ id: PlaylistID, to name: String) async throws {
        try await editCatalogue { database in
            try await database.renamePlaylist(id, to: name)
        }
    }
    public func deletePlaylist(_ id: PlaylistID) async throws {
        try await editCatalogue { database in
            try await database.deletePlaylist(id)
        }
    }
    public func restorePlaylist(_ id: PlaylistID) async throws {
        try await editCatalogue { database in
            try await database.restorePlaylist(id)
        }
    }
    public func permanentlyDeletePlaylist(_ id: PlaylistID, expectedInstallationID: UUID? = nil) async throws {
        try await editCatalogue { database in
            try validateInstallation(expectedInstallationID)
            try await database.permanentlyDeletePlaylist(id)
        }
    }
    public func embeddedMetadata(trackID: TrackID) async throws -> EmbeddedMetadataPayload? {
        try await withCatalogueUse { database, _ in
            try await database.embeddedMetadata(trackID: trackID)
        }
    }
    public func lyrics(trackID: TrackID) async throws -> [LyricsEntry] {
        try await withCatalogueUse { database, _ in
            try await database.lyrics(trackID: trackID)
        }
    }
    public func nowPlayingLyrics(trackID: TrackID) async throws -> NowPlayingLyrics? {
        try await withCatalogueUse { database, _ in
            guard let track = try await database.track(id: trackID) else { return nil }
            return .init(track: track, entries: try await database.lyrics(trackID: trackID))
        }
    }
    public func saveLyrics(_ entry: LyricsEntry) async throws {
        try await editCatalogue { database in
            try await database.saveLyrics(entry)
        }
    }
    public func deleteLyrics(_ id: UUID) async throws {
        try await editCatalogue { database in
            try await database.deleteLyrics(id)
        }
    }

    /// Builds a dry-run only. The caller must explicitly confirm before any source
    /// file is copied, backed up, or changed.
    public func tagWritePreviews(album: Album, discs: [Disc], tracksByDisc: [DiscID: [Track]], albumCredits: [ContributorCredit], trackCredits: [TrackID: [ContributorCredit]], expectedInstallationID: UUID? = nil) async throws -> [FLACTagWriteCoordinator.Preview] {
        try await withCatalogueUse { database, context in
            try validateInstallation(expectedInstallationID)
            let albumArtist = albumCredits.first(where: { $0.role == .albumArtist }).map { $0.creditedName ?? $0.contributor.name }
            var previews: [FLACTagWriteCoordinator.Preview] = []
            for disc in discs {
                for track in tracksByDisc[disc.id] ?? [] {
                    let asset = try await self.playbackURL(for: track.id, using: database, context: context)
                    var changes: [String: String] = [
                        "TITLE": track.title,
                        "ALBUM": album.title,
                        "TRACKNUMBER": String(track.number),
                        "DISCNUMBER": String(disc.number)
                    ]
                    if let year = album.releaseYear { changes["DATE"] = String(year) }
                    if let albumArtist { changes["ALBUMARTIST"] = albumArtist }
                    if let artist = trackCredits[track.id]?.first(where: { $0.role == .performer || $0.role == .soloist || $0.role == .featuredArtist }).map({ $0.creditedName ?? $0.contributor.name }) ?? albumArtist { changes["ARTIST"] = artist }
                    let plan = FLACTagWriteCoordinator.PlannedWrite(trackID: track.id.rawValue, trackTitle: track.title, sourcePath: asset.url.path, changes: changes)
                    previews.append(try FLACTagWriteCoordinator().preview(plan))
                }
            }
            return previews
        }
    }

    public func executeTagWrite(
        previews: [FLACTagWriteCoordinator.Preview], expectedInstallationID: UUID
    ) async throws -> FLACTagWriteCoordinator.Journal {
        try await executeTagWrite(previews: previews, expectedInstallationID: expectedInstallationID) {}
    }

    func executeTagWrite(
        previews: [FLACTagWriteCoordinator.Preview], expectedInstallationID: UUID,
        beforeWrite: @escaping @Sendable () async -> Void
    ) async throws -> FLACTagWriteCoordinator.Journal {
        try await withCatalogueUse { _, _ in
            try validateInstallation(expectedInstallationID)
            guard !isTagWriteRunning else {
                throw DatabaseError.invalidOperation("Wait for the active FLAC tag write to finish, then preview the changes again.")
            }
            for preview in previews where preview.isWritable {
                try validateRecoveryFixtureURL(URL(fileURLWithPath: preview.planned.sourcePath))
            }
            let directory = try tagWriteBackupDirectory()
            isTagWriteRunning = true
            defer { isTagWriteRunning = false }
            // Once started, let the worker finish its backups and journal even
            // if the presenting task is cancelled.
            return try await Task.detached(priority: .userInitiated) {
                await beforeWrite()
                return try FLACTagWriteCoordinator().execute(previews, backupRoot: directory)
            }.value
        }
    }

    public func tagWriteBackupDirectory() throws -> URL {
        try applicationSupportDirectory().appending(path: "TagWriteBackups", directoryHint: .isDirectory)
    }
    public func addTrack(_ trackID: TrackID, toPlaylist id: PlaylistID, itemID: UUID = UUID()) async throws {
        try await editCatalogue { database in
            try await database.addTrack(trackID, to: id, itemID: itemID)
        }
    }
    public func addTracks(_ additions: [PlaylistTrackAddition], toPlaylist id: PlaylistID) async throws {
        try await editCatalogue { database in
            try await database.addTracks(additions, to: id)
        }
    }
    public func removePlaylistItem(_ id: UUID) async throws {
        try await editCatalogue { database in
            try await database.removePlaylistItem(id)
        }
    }
    public func movePlaylistItem(_ id: UUID, to position: Int) async throws {
        try await editCatalogue { database in
            try await database.movePlaylistItem(id, to: position)
        }
    }
    public func movePlaylistItem(_ id: UUID, in playlistID: PlaylistID, before targetID: UUID?, expectedItemIDs: [UUID]) async throws {
        try await editCatalogue { database in
            try await database.movePlaylistItem(id, in: playlistID, before: targetID, expectedItemIDs: expectedItemIDs)
        }
    }
    public func movePlaylistItem(_ id: UUID, in playlistID: PlaylistID, adjacentTo neighborID: UUID, expectedItemIDs: [UUID]) async throws {
        try await editCatalogue { database in
            try await database.movePlaylistItem(id, in: playlistID, adjacentTo: neighborID, expectedItemIDs: expectedItemIDs)
        }
    }
    public func softDeleteAlbum(_ id: AlbumID) async throws {
        try await editCatalogue { database in
            try await database.softDeleteAlbum(id)
        }
    }
    public func permanentlyDeleteAlbum(_ id: AlbumID, expectedInstallationID: UUID? = nil) async throws {
        try await editCatalogue { database in
            try validateInstallation(expectedInstallationID)
            try await database.permanentlyDeleteAlbum(id)
        }
    }
    public func exportCatalogue(to url: URL) async throws {
        try await withCatalogueUse { database, _ in
            let json = try await database.catalogueExportJSON()
            try json.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    public func exportCatalogueCSV(to url: URL) async throws {
        try await withCatalogueUse { database, _ in
            let csv = try await database.catalogueExportCSV()
            try csv.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    public func catalogueCleanupPreview() async throws -> CatalogueCleanupPreview {
        try await withCatalogueUse { database, _ in
            try await database.catalogueCleanupPreview()
        }
    }

    public func performCatalogueCleanup(_ options: CatalogueCleanupOptions, expectedInstallationID: UUID? = nil) async throws -> CatalogueCleanupResult {
        try await runCatalogueMaintenance(.cleanup, expectedInstallationID: expectedInstallationID) {
            try await self.performCatalogueCleanupUncoordinated(options)
        }
    }

    private func runCatalogueMaintenance<Value: Sendable>(
        _ kind: LibraryTransferActivity.Kind, expectedInstallationID: UUID?,
        _ operation: @escaping @MainActor () async throws -> Value
    ) async throws -> Value {
        let installationID = expectedInstallationID ?? catalogueInstallationID
        return try await transferQueue.run(kind) {
            try self.validateInstallation(installationID)
            return try await operation()
        }
    }

    private func performCatalogueCleanupUncoordinated(_ options: CatalogueCleanupOptions) async throws -> CatalogueCleanupResult {
        guard isReady else { throw DatabaseError.notFound("Ready catalogue") }
        return try await catalogueAdmission.withMaintenance { context in
            let recoveryArchive = try await createLocalRecoveryArchive(reason: "before-cleanup", using: context)
            try CompleteCatalogueArchive.verify(at: recoveryArchive)
            try Task.checkCancellation()
            guard let database else { throw DatabaseError.notFound("Catalogue database") }
            let result = try await database.performCatalogueCleanup(options)
            try await reloadAfterMaintenanceCommit(using: context)
            catalogueMaintenanceStatus = result.totalCount == 0
                ? "Cleanup found nothing to remove; recovery archive kept at \(recoveryArchive.lastPathComponent)"
                : "Removed \(result.totalCount) unused record(s); recovery archive kept at \(recoveryArchive.lastPathComponent)"
            return result
        }
    }

    public func exportCompleteCatalogueArchive(to destinationDirectory: URL) async throws -> URL {
        try await exportCompleteCatalogueArchive(to: destinationDirectory) {}
    }

    func exportCompleteCatalogueArchive(
        to destinationDirectory: URL, beforeCapture: @escaping @MainActor () async -> Void
    ) async throws -> URL {
        try await transferQueue.run(.archiveExport) {
            try self.validateRecoveryFixtureURL(destinationDirectory)
            let accessed = destinationDirectory.startAccessingSecurityScopedResource()
            defer { if accessed { destinationDirectory.stopAccessingSecurityScopedResource() } }
            guard accessed || self.hasRecoveryFixtureAccess(to: destinationDirectory) else { throw DatabaseError.invalidOperation("Permission to write to the selected archive destination was not available.") }
            let archive = try await self.captureCompleteCatalogueArchive(to: destinationDirectory, beforeCapture: beforeCapture)
            self.catalogueMaintenanceStatus = "Exported complete catalogue archive \(archive.lastPathComponent)"
            return archive
        }
    }

    public func restoreCompleteCatalogueArchive(from archiveURL: URL, expectedInstallationID: UUID? = nil) async throws {
        try await runCatalogueMaintenance(.archiveRestore, expectedInstallationID: expectedInstallationID) {
            try await self.restoreCompleteCatalogueArchiveUncoordinated(from: archiveURL)
        }
    }

    private func restoreCompleteCatalogueArchiveUncoordinated(from archiveURL: URL) async throws {
        try validateRecoveryFixtureURL(archiveURL)
        guard catalogueAdmission.phase != .reviewRequired else { throw CatalogueAdmission.Failure.reviewRequired }
        // Do not retain the old connection across file replacement or rollback.
        guard isReady, database != nil, let managedArtworkStore else { throw DatabaseError.notFound("Catalogue database") }
        let accessed = archiveURL.startAccessingSecurityScopedResource()
        defer { if accessed { archiveURL.stopAccessingSecurityScopedResource() } }
        guard accessed || hasRecoveryFixtureAccess(to: archiveURL) else { throw DatabaseError.invalidOperation("Permission to read the selected catalogue archive was not available.") }

        let supportDirectory = try applicationSupportDirectory()
        let stagingParent = supportDirectory.appending(path: "RestoreStaging", directoryHint: .isDirectory)
        let liveArtworkDirectory = managedArtworkStore.directory
        let staged = try await Task.detached(priority: .userInitiated) {
            try CompleteCatalogueArchive.stageRestore(
                from: archiveURL,
                in: stagingParent,
                liveArtworkDirectory: liveArtworkDirectory
            )
        }.value
        let stagingDirectory = staged.databaseURL.deletingLastPathComponent()
        defer { try? FileManager.default.removeItem(at: stagingDirectory) }
        try await catalogueAdmission.withMaintenance { context in
            try await installCompleteCatalogueArchive(staged, in: supportDirectory, using: context)
        }
    }

    private func installCompleteCatalogueArchive(
        _ staged: StagedCatalogueRestore, in supportDirectory: URL, using context: CatalogueAdmission.Context
    ) async throws {
        guard let catalogueURL, database != nil, let managedArtworkStore else { throw DatabaseError.notFound("Catalogue database") }
        let liveArtworkDirectory = managedArtworkStore.directory
        let recoveryArchive = try await createLocalRecoveryArchive(reason: "before-archive-restore", using: context)
        try CompleteCatalogueArchive.verify(at: recoveryArchive)
        try Task.checkCancellation()
        let rollbackDirectory = supportDirectory.appending(path: "RestoreRollback-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: rollbackDirectory, withIntermediateDirectories: true)
        let rollbackDatabase = rollbackDirectory.appending(path: CompleteCatalogueArchive.databaseFileName)
        let rollbackArtwork = rollbackDirectory.appending(path: CompleteCatalogueArchive.artworkDirectoryName, directoryHint: .isDirectory)
        let hadArtwork = FileManager.default.fileExists(atPath: liveArtworkDirectory.path)
        do {
            try await closeDatabaseForReplacement()
        } catch {
            try? FileManager.default.removeItem(at: rollbackDirectory)
            throw error
        }
        let partialCopyFixtureRoot = takePartialCopyFixtureRoot()
        let partialArtworkCopyFixtureRoot = takePartialArtworkCopyFixtureRoot()
        let moveFailure = takeRecoveryFixtureMoveFailure()
        let moveFixtureRoot = recoveryFixtureDirectory
        var databaseMoved = false
        var artworkMoved = false
        do {
            try removeRecoverySidecars(for: catalogueURL)
            try await Task.detached(priority: .userInitiated) {
                try Self.moveRecoveryOriginal(from: catalogueURL, to: rollbackDatabase, failureFixtureRoot: moveFailure == .database ? moveFixtureRoot : nil)
            }.value
            databaseMoved = true
            if hadArtwork {
                try await Task.detached(priority: .userInitiated) {
                    try Self.moveRecoveryOriginal(from: liveArtworkDirectory, to: rollbackArtwork, failureFixtureRoot: moveFailure == .artwork ? moveFixtureRoot : nil)
                }.value
                artworkMoved = true
            }
            try await Task.detached(priority: .userInitiated) {
                try Self.copyRecoveryDatabase(from: staged.databaseURL, to: catalogueURL, partialCopyFixtureRoot: partialCopyFixtureRoot)
                try Self.copyRecoveryArtwork(from: staged.artworkDirectory, to: liveArtworkDirectory, partialCopyFixtureRoot: partialArtworkCopyFixtureRoot)
            }.value
            try checkRecoveryFixtureInstallation()
            let restored = try MusicDatabase(url: catalogueURL)
            self.database = restored
            try await restored.migrate()
            try await restored.remapManagedArtworkPaths(staged.artworkPathMappings)
            self.managedArtworkStore = .init(directory: managedArtworkStore.directory)
            try await reloadAfterMaintenanceCommit(using: context)
            try? FileManager.default.removeItem(at: rollbackDirectory)
            catalogueMaintenanceStatus = "Restored revision \(staged.manifest.revision); previous catalogue archived as \(recoveryArchive.lastPathComponent)"
            catalogueDidReplace()
        } catch {
            let restoreFailure = error.localizedDescription
            do {
                try await self.database?.close()
                self.database = nil
                try checkRecoveryFixtureRollback()
                let manager = FileManager.default
                guard databaseMoved
                        ? manager.fileExists(atPath: rollbackDatabase.path)
                        : manager.fileExists(atPath: catalogueURL.path) && !manager.fileExists(atPath: rollbackDatabase.path),
                      !hadArtwork || (artworkMoved
                        ? manager.fileExists(atPath: rollbackArtwork.path)
                        : manager.fileExists(atPath: liveArtworkDirectory.path) && !manager.fileExists(atPath: rollbackArtwork.path)) else {
                    throw DatabaseError.invalidOperation("Previous catalogue rollback files are unavailable.")
                }
                try removeRecoverySidecars(for: catalogueURL)
                if databaseMoved {
                    if manager.fileExists(atPath: catalogueURL.path) { try manager.removeItem(at: catalogueURL) }
                    try manager.moveItem(at: rollbackDatabase, to: catalogueURL)
                }
                try checkRecoveryFixtureRollback(at: .afterDatabase)
                if artworkMoved {
                    if manager.fileExists(atPath: liveArtworkDirectory.path) { try manager.removeItem(at: liveArtworkDirectory) }
                    try manager.moveItem(at: rollbackArtwork, to: liveArtworkDirectory)
                } else if !hadArtwork, manager.fileExists(atPath: liveArtworkDirectory.path) {
                    try manager.removeItem(at: liveArtworkDirectory)
                }
                try checkRecoveryFixtureRollback(at: .afterArtwork)
                let recovered = try MusicDatabase(url: catalogueURL)
                try await recovered.migrate()
                self.database = recovered
                self.managedArtworkStore = .init(directory: managedArtworkStore.directory)
                try await reloadAfterMaintenanceCommit(using: context)
            } catch {
                self.database = nil
                let report = RestoreRecoveryError(outcome: .recoveryIncomplete, restoreFailure: restoreFailure, recoveryFailure: error.localizedDescription, recoveryURL: recoveryArchive)
                try catalogueAdmission.requireReview(using: context)
                recoveryReviewMessage = report.localizedDescription
                catalogueMaintenanceStatus = report.localizedDescription
                catalogueInstallationID = UUID()
                throw report
            }
            try? FileManager.default.removeItem(at: rollbackDirectory)
            let report = RestoreRecoveryError(outcome: .restoredPreviousCatalogue, restoreFailure: restoreFailure, recoveryFailure: nil, recoveryURL: recoveryArchive)
            catalogueMaintenanceStatus = report.localizedDescription
            throw report
        }
    }

    public func resetCatalogue(confirmation: String, expectedInstallationID: UUID? = nil) async throws -> URL {
        guard confirmation == "RESET" else { throw DatabaseError.invalidOperation("Type RESET exactly before clearing the catalogue.") }
        return try await runCatalogueMaintenance(.reset, expectedInstallationID: expectedInstallationID) {
            try await self.resetCatalogueUncoordinated(confirmation: confirmation)
        }
    }

    private func resetCatalogueUncoordinated(confirmation: String) async throws -> URL {
        guard isReady else { throw DatabaseError.notFound("Ready catalogue") }
        return try await catalogueAdmission.withMaintenance { context in
            try await resetCatalogue(confirmation: confirmation, using: context)
        }
    }

    private func resetCatalogue(confirmation: String, using context: CatalogueAdmission.Context) async throws -> URL {
        guard let database, let managedArtworkStore else { throw DatabaseError.notFound("Catalogue database") }
        let recoveryArchive = try await createLocalRecoveryArchive(reason: "before-reset", using: context)
        try CompleteCatalogueArchive.verify(at: recoveryArchive)
        try Task.checkCancellation()
        let manager = FileManager.default
        let supportDirectory = try applicationSupportDirectory()
        let artworkDirectory = managedArtworkStore.directory
        let displacedArtwork = supportDirectory.appending(path: "ResetArtwork-\(UUID().uuidString)", directoryHint: .isDirectory)
        let hadArtwork = manager.fileExists(atPath: artworkDirectory.path)
        if hadArtwork {
            try manager.moveItem(at: artworkDirectory, to: displacedArtwork)
        }
        var createdArtworkDirectory = false
        do {
            try manager.createDirectory(at: artworkDirectory, withIntermediateDirectories: false)
            createdArtworkDirectory = true
            try checkRecoveryFixtureInstallation()
            try await database.resetCataloguePreservingStorageRoots(confirmation: confirmation)
        } catch {
            let resetError = error
            do {
                try checkRecoveryFixtureRollback()
                if createdArtworkDirectory { try manager.removeItem(at: artworkDirectory) }
                if hadArtwork { try manager.moveItem(at: displacedArtwork, to: artworkDirectory) }
            } catch {
                let message = "Reset failed: \(resetError.localizedDescription) Artwork rollback failed: \(error.localizedDescription) Verified recovery archive: \(recoveryArchive.path)"
                try catalogueAdmission.requireReview(using: context)
                recoveryReviewMessage = message
                catalogueMaintenanceStatus = message
                catalogueInstallationID = UUID()
                throw DatabaseError.invalidOperation(message)
            }
            throw resetError
        }
        if hadArtwork { try? manager.removeItem(at: displacedArtwork) }
        defer { catalogueDidReplace() }
        try await reloadAfterMaintenanceCommit(using: context)
        catalogueMaintenanceStatus = "Catalogue reset; music folders preserved and recovery archive kept at \(recoveryArchive.lastPathComponent)"
        return recoveryArchive
    }

    private func reloadAfterMaintenanceCommit(using context: CatalogueAdmission.Context) async throws {
        // Wait for committed changes to publish even if the caller cancels.
        try await Task { try await self.reload(using: context) }.value
    }

    public func publishSnapshot(to directory: URL) async throws -> SnapshotManifest {
        try await transferQueue.run(.sharing) { try await self.publishSnapshotUncoordinated(to: directory) }
    }

    private func publishSnapshotUncoordinated(to directory: URL) async throws -> SnapshotManifest {
        try validateRecoveryFixtureURL(directory)
        let (revision, artwork) = try await withCatalogueUse { database, _ in
            let capture = try await database.publicationArtworkCapture()
            let store = managedArtworkStore
            let artwork = try await Task.detached(priority: .utility) {
                try SnapshotArtwork.prepare(json: capture.json, selectedFrontPaths: capture.selectedFrontPaths, store: store)
            }.value
            return (capture.revision, artwork)
        }
        let fixtureAccess = hasRecoveryFixtureAccess(to: directory)
        return try await Task.detached(priority: .utility) {
            let accessed = directory.startAccessingSecurityScopedResource()
            defer { if accessed { directory.stopAccessingSecurityScopedResource() } }
            guard accessed || fixtureAccess else { throw DatabaseError.invalidOperation("Permission to access the snapshot destination was not available.") }
            return try SnapshotPublisher.publishCatalogue(json: artwork.json, revision: revision, to: directory, coverBlobs: artwork.blobs)
        }.value
    }
    public func setSnapshotDestination(_ url: URL) throws {
        guard permitsBackgroundServices else { throw DatabaseError.invalidOperation("Fixture sharing preferences are disabled.") }
        guard !transferQueue.isBusy else {
            throw DatabaseError.invalidOperation("Wait for sharing, backup and recovery tasks to finish before changing the destination.")
        }
        let bookmark = try makeSecurityScopedBookmark(for: url)
        UserDefaults.standard.set(bookmark, forKey: snapshotDestinationBookmarkKey)
        snapshotDestinationPath = url.path
        snapshotPublishStatus = "Ready to publish"
        masterBackupStatus = "Ready to back up master database"
    }
    public func publishSnapshotNow() async throws {
        try await transferQueue.run(.sharing) { try await self.publishSnapshotNowUncoordinated() }
    }

    private func publishSnapshotNowUncoordinated() async throws {
        guard let destination = resolvedSnapshotDestination() else { throw DatabaseError.invalidOperation("Choose a snapshot destination first.") }
        let manifest = try await publishSnapshotUncoordinated(to: destination)
        let revision = manifest.sourceCatalogueRevision
        lastPublishedRevision = revision
        publicationSchedule.markPublished(revision)
        lastPublishedAt = manifest.createdAt
        snapshotPublishStatus = "Published revision \(revision)"
        lastSnapshotPublishFailure = nil
        if permitsBackgroundServices {
            UserDefaults.standard.set(revision, forKey: lastPublishedRevisionKey)
            UserDefaults.standard.set(lastPublishedAt, forKey: lastPublishedAtKey)
            UserDefaults.standard.removeObject(forKey: snapshotPublicationInvalidatedKey)
            UserDefaults.standard.removeObject(forKey: lastSnapshotPublishFailureKey)
        }
        isSnapshotPublishPending = publicationSchedule.needsPublication
    }

    public func createMasterBackupNow() async throws {
        try await createMasterBackupNow { database, archive in
            try await MasterBackupArchive.create(database: database, in: archive)
        }
    }

    func createMasterBackupNow(
        capture: @escaping @Sendable (MusicDatabase, URL) async throws -> MasterBackupManifest
    ) async throws {
        try await transferQueue.run(.databaseBackup) {
            guard let destination = self.recoveryFixtureDirectory ?? self.resolvedSnapshotDestination() else {
                throw DatabaseError.invalidOperation("Choose a snapshot destination first.")
            }
            let archive = destination.appending(path: "MasterBackups", directoryHint: .isDirectory)
            try self.validateRecoveryFixtureURL(archive)
            let fixtureAccess = self.hasRecoveryFixtureAccess(to: archive)
            let manifest = try await self.withCatalogueUse { database, _ in
                try await Task.detached(priority: .utility) {
                    let accessed = destination.startAccessingSecurityScopedResource()
                    defer { if accessed { destination.stopAccessingSecurityScopedResource() } }
                    guard accessed || fixtureAccess else {
                        throw DatabaseError.invalidOperation("Permission to access the master-backup destination was not available.")
                    }
                    let manifest = try await capture(database, archive)
                    try MasterBackupArchive.retain(in: archive)
                    return manifest
                }.value
            }
            if self.permitsBackgroundServices {
                UserDefaults.standard.set(manifest.revision, forKey: self.lastMasterBackupRevisionKey)
                UserDefaults.standard.set(manifest.createdAt, forKey: self.lastMasterBackupAtKey)
            }
            self.masterBackupStatus = "Backed up revision \(manifest.revision) at \(manifest.createdAt.formatted(date: .abbreviated, time: .shortened))"
        }
    }

    public func restoreMasterBackup(from manifestURL: URL, expectedInstallationID: UUID? = nil) async throws {
        try await runCatalogueMaintenance(.databaseRestore, expectedInstallationID: expectedInstallationID) {
            try await self.restoreMasterBackupUncoordinated(from: manifestURL)
        }
    }

    private func restoreMasterBackupUncoordinated(from manifestURL: URL) async throws {
        try validateRecoveryFixtureURL(manifestURL)
        guard catalogueAdmission.phase != .reviewRequired else { throw CatalogueAdmission.Failure.reviewRequired }
        guard isReady, catalogueURL != nil, database != nil else { throw DatabaseError.notFound("Catalogue database") }
        let accessed = manifestURL.startAccessingSecurityScopedResource()
        defer { if accessed { manifestURL.stopAccessingSecurityScopedResource() } }
        guard accessed || hasRecoveryFixtureAccess(to: manifestURL) else { throw DatabaseError.invalidOperation("Permission to access the selected master backup was not available.") }
        let archive = manifestURL.deletingLastPathComponent()
        let manifest = try JSONDecoder().decode(MasterBackupManifest.self, from: Data(contentsOf: manifestURL))
        let backupURL = try MasterBackupArchive.validatedBackupURL(for: manifest, in: archive)
        let staging = try applicationSupportDirectory().appending(path: "RestoreStaging/DatabaseRestore-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: staging) }
        let stagedURL = staging.appending(path: manifest.fileName)
        try await Task.detached(priority: .userInitiated) {
            try FileManager.default.copyItem(at: backupURL, to: stagedURL)
            try await MasterBackupArchive.verify(manifest, in: staging)
        }.value
        try await catalogueAdmission.withMaintenance { context in
            try await installMasterBackup(from: stagedURL, revision: manifest.revision, using: context)
        }
    }

    private func installMasterBackup(
        from backupURL: URL, revision: Int64, using context: CatalogueAdmission.Context
    ) async throws {
        guard let catalogueURL, database != nil else { throw DatabaseError.notFound("Catalogue database") }
        let recoveryDirectory = catalogueURL.deletingLastPathComponent().appending(path: "Recovery", directoryHint: .isDirectory)
        try Task.checkCancellation()
        try FileManager.default.createDirectory(at: recoveryDirectory, withIntermediateDirectories: true)
        let recoveryURL = recoveryDirectory.appending(path: "MusicLibrary-before-restore-\(Int64(Date.now.timeIntervalSince1970))-\(UUID().uuidString).sqlite")
        try await closeDatabaseForReplacement()
        let partialCopyFixtureRoot = takePartialCopyFixtureRoot()
        let moveFailure = takeRecoveryFixtureMoveFailure()
        var databaseMoved = false
        do {
            try removeRecoverySidecars(for: catalogueURL)
            try Self.moveRecoveryOriginal(from: catalogueURL, to: recoveryURL, failureFixtureRoot: moveFailure == .database ? recoveryFixtureDirectory : nil)
            databaseMoved = true
            try MusicDatabase.verifyStandaloneBackupFile(at: recoveryURL)
            try Self.copyRecoveryDatabase(from: backupURL, to: catalogueURL, partialCopyFixtureRoot: partialCopyFixtureRoot)
            try checkRecoveryFixtureInstallation()
            let restored = try MusicDatabase(url: catalogueURL)
            database = restored
            try await restored.migrate()
            try await reloadAfterMaintenanceCommit(using: context)
            masterBackupStatus = "Restored revision \(revision); previous master kept in Recovery"
            catalogueDidReplace()
        } catch {
            let restoreFailure = error.localizedDescription
            do {
                try await database?.close()
                database = nil
                try checkRecoveryFixtureRollback()
                let manager = FileManager.default
                guard databaseMoved
                        ? manager.fileExists(atPath: recoveryURL.path)
                        : manager.fileExists(atPath: catalogueURL.path) && !manager.fileExists(atPath: recoveryURL.path) else {
                    throw DatabaseError.invalidOperation("Previous database recovery file is unavailable.")
                }
                try removeRecoverySidecars(for: catalogueURL)
                if databaseMoved {
                    if manager.fileExists(atPath: catalogueURL.path) { try manager.removeItem(at: catalogueURL) }
                    try manager.moveItem(at: recoveryURL, to: catalogueURL)
                }
                try checkRecoveryFixtureRollback(at: .afterDatabase)
                let recovered = try MusicDatabase(url: catalogueURL)
                try await recovered.migrate()
                database = recovered
                try await reloadAfterMaintenanceCommit(using: context)
            } catch {
                database = nil
                let recoveryLocation = FileManager.default.fileExists(atPath: recoveryURL.path) ? recoveryURL : catalogueURL
                let report = RestoreRecoveryError(outcome: .recoveryIncomplete, restoreFailure: restoreFailure, recoveryFailure: error.localizedDescription, recoveryURL: recoveryLocation)
                try catalogueAdmission.requireReview(using: context)
                recoveryReviewMessage = report.localizedDescription
                masterBackupStatus = report.localizedDescription
                catalogueInstallationID = UUID()
                throw report
            }
            let report = RestoreRecoveryError(outcome: .restoredPreviousCatalogue, restoreFailure: restoreFailure, recoveryFailure: nil, recoveryURL: catalogueURL)
            masterBackupStatus = report.localizedDescription
            throw report
        }
    }
    public func flushPendingSnapshotPublication(maximumWait: Duration = .seconds(3)) async {
        guard publicationSchedule.needsPublication else { return }
        let publication = Task { @MainActor [weak self] in
            guard let self else { return }
            do { try await self.publishSnapshotNow() }
            catch { self.isSnapshotPublishPending = false; self.snapshotPublishStatus = "Background publish deferred: \(error.localizedDescription)" }
        }
        let completed = await withTaskGroup(of: Bool.self) { group in
            group.addTask { await publication.value; return true }
            group.addTask { try? await Task.sleep(for: maximumWait); return false }
            let result = await group.next() ?? false
            group.cancelAll()
            return result
        }
        if !completed { snapshotPublishStatus = "Publish continues in the background." }
    }
    public func verifyFingerprints() async throws {
        try await verifyFingerprints { jobs in
            await Task.detached(priority: .utility) {
                jobs.compactMap { job -> AssetFingerprinting.Result? in
                    guard !Task.isCancelled else { return nil }
                    let accessed = job.rootURL.startAccessingSecurityScopedResource()
                    defer { if accessed { job.rootURL.stopAccessingSecurityScopedResource() } }
                    return try? AssetFingerprinting.fingerprint(job)
                }
            }.value
        }
    }

    func verifyFingerprints(
        using fingerprint: @Sendable ([AssetFingerprinting.Job]) async -> [AssetFingerprinting.Result]
    ) async throws {
        try await withCatalogueUse { database, context in
            try await self.refreshStorageRootAccess(using: database, context: context)
            let jobs = try await database.assetFingerprintCandidates().compactMap { candidate -> AssetFingerprinting.Job? in
                guard let root = storageRoots.first(where: { $0.id == candidate.rootID }) else { return nil }
                let state = resolveSecurityScopedBookmark(root)
                guard state.status == .available, let rootURL = state.url else { return nil }
                return .init(id: candidate.id, rootURL: rootURL, url: rootURL.appending(path: candidate.relativePath))
            }
            let fingerprints = await fingerprint(jobs)
            for fingerprint in fingerprints {
                try await database.recordAssetFingerprint(fingerprint.id, contentHash: fingerprint.contentHash, quickSignature: fingerprint.quickSignature)
            }
            try await self.reload(using: context)
        }
    }

    private func refreshAvailableAssetStatuses(using database: MusicDatabase) async throws {
        let candidates = try await database.assetFingerprintCandidates()
        let candidatesByRoot = Dictionary(grouping: candidates, by: \.rootID)
        for root in storageRoots {
            guard let rootCandidates = candidatesByRoot[root.id], !rootCandidates.isEmpty else { continue }
            let state = resolveSecurityScopedBookmark(root)
            guard state.status == .available, let rootURL = state.url else { continue }
            let accessed = rootURL.startAccessingSecurityScopedResource()
            defer { if accessed { rootURL.stopAccessingSecurityScopedResource() } }
            guard accessed else { continue }
            for candidate in rootCandidates {
                let url = rootURL.appending(path: candidate.relativePath)
                let availability: DigitalAssetAvailability = FileManager.default.fileExists(atPath: url.path) ? .available : .missing
                try await database.updateAssetAvailability(candidate.id, to: availability)
            }
        }
    }

    public func startImportScan(rootID: StorageRootID, expectedInstallationID: UUID? = nil) async throws -> ImportBatchID {
        try await startImportScan(rootID: rootID, folderURL: nil, expectedInstallationID: expectedInstallationID)
    }

    public func startImportScan(containing folderURL: URL, expectedInstallationID: UUID? = nil) async throws -> ImportBatchID {
        try await startImportScan(rootID: nil, folderURL: folderURL, expectedInstallationID: expectedInstallationID)
    }

    private func startImportScan(rootID: StorageRootID?, folderURL: URL?, expectedInstallationID: UUID? = nil) async throws -> ImportBatchID {
        let context = try catalogueAdmission.beginOperation()
        do {
            try validateInstallation(expectedInstallationID)
            return try await prepareImportScan(rootID: rootID, folderURL: folderURL, context: context)
        } catch {
            catalogueAdmission.endOperation(context)
            throw error
        }
    }

    private func prepareImportScan(rootID: StorageRootID?, folderURL: URL?, context: CatalogueAdmission.Context) async throws -> ImportBatchID {
        guard let database else { throw DatabaseError.notFound("Catalogue database") }
        try await refreshStorageRootAccess(using: database, context: context)
        let root: StorageRoot
        let rootURL: URL
        if let rootID {
            guard let registeredRoot = storageRoots.first(where: { $0.id == rootID }) else { throw DatabaseError.notFound("Storage root") }
            let resolved = resolveSecurityScopedBookmark(registeredRoot)
            guard resolved.status == .available, let url = resolved.url else { throw DatabaseError.invalidOperation("The selected storage root is not available.") }
            root = registeredRoot
            rootURL = url
        } else {
            let matchingRoots = storageRoots.compactMap { root -> (StorageRoot, URL)? in
                let resolved = resolveSecurityScopedBookmark(root)
                guard let folderURL, resolved.status == .available, let rootURL = resolved.url else { return nil }
                guard RegisteredPathSecurity.contains(folderURL, within: rootURL) else { return nil }
                return (root, rootURL)
            }
            guard let match = matchingRoots.max(by: { $0.1.path.count < $1.1.path.count }) else {
                throw DatabaseError.invalidOperation("Choose an album folder inside one of the registered music folders.")
            }
            (root, rootURL) = match
        }
        let scanURL = (folderURL ?? rootURL).standardizedFileURL
        guard RegisteredPathSecurity.contains(scanURL, within: rootURL) else {
            throw DatabaseError.invalidOperation("The selected album folder must be inside its registered music folder.")
        }
        let scannedRoot = RegisteredPathSecurity.resolvedURL(scanURL) == RegisteredPathSecurity.resolvedURL(rootURL)
        guard let relativeDirectory = RegisteredPathSecurity.relativePath(of: scanURL, within: rootURL) else {
            throw DatabaseError.invalidOperation("Unable to derive a safe registered-root-relative folder path.")
        }
        let batch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: scanURL.path)
        await refreshImportBatches(using: database)
        let progressSink: @Sendable (ImportScanProgress) -> Void = { [weak self, batchID = batch.id] progress in
            Task { @MainActor in
                self?.recordImportScanProgress(progress, for: batchID)
            }
        }
        registerImportScan(batchID: batch.id, database: database, context: context) { [weak self, database] in
            let rootAccessed = rootURL.startAccessingSecurityScopedResource()
            let scanAccessed = scannedRoot ? false : scanURL.startAccessingSecurityScopedResource()
            defer {
                if scanAccessed { scanURL.stopAccessingSecurityScopedResource() }
                if rootAccessed { rootURL.stopAccessingSecurityScopedResource() }
            }
            guard rootAccessed, scannedRoot || scanAccessed else {
                try? await database.finishImportBatch(batch.id, status: .failed, errorSummary: "Permission to access the selected folder was not available.")
                return
            }
            let rawResult = ImportScanner().scan(
                rootURL: scanURL,
                isCancelled: { Task.isCancelled },
                onProgress: progressSink
            )
            let candidates = rawResult.candidates.map { $0.prefixed(relativeDirectory: relativeDirectory) }
            do {
                for (index, candidate) in candidates.enumerated() {
                    if Task.isCancelled { break }
                    try await database.recordImportCandidate(batchID: batch.id, payload: candidate)
                    if index.isMultiple(of: 20) { await self?.refreshImportBatches(using: database) }
                }
                for error in rawResult.errors { try await database.recordImportError(batchID: batch.id, message: error) }
                let status: ImportBatchStatus = (rawResult.wasCancelled || Task.isCancelled) ? .cancelled : .completed
                try await database.finishImportBatch(batch.id, status: status, errorSummary: rawResult.errors.first)
                if status == .completed, scannedRoot {
                    try await database.reconcileCompletedScan(batchID: batch.id, rootID: root.id, discoveredRelativePaths: candidates.map(\.relativePath))
                }
            } catch {
                try? await database.finishImportBatch(batch.id, status: .failed, errorSummary: error.localizedDescription)
            }
        }
        return batch.id
    }

    /// Takes ownership of the scan admission context, through worker exit
    /// and final publication. The stored worker remains the cancellation target.
    func registerImportScan(batchID: ImportBatchID, database: MusicDatabase, context: CatalogueAdmission.Context,
                            operation: @escaping @Sendable () async -> Void) {
        let worker = Task.detached(operation: operation)
        scanTasks[batchID] = worker
        let admission = catalogueAdmission
        Task { [weak self] in
            defer { admission.endOperation(context) }
            await worker.value
            await self?.refreshImportBatches(using: database)
            self?.clearImportScanProgress(for: batchID)
        }
    }

    public func cancelImportScan(_ batchID: ImportBatchID) async {
        scanTasks[batchID]?.cancel()
    }

    private func recordImportScanProgress(_ progress: ImportScanProgress, for batchID: ImportBatchID) {
        guard scanTasks[batchID] != nil, importBatches.first(where: { $0.id == batchID })?.status == .scanning else { return }
        importScanProgress[batchID] = progress
    }

    private func clearImportScanProgress(for batchID: ImportBatchID) {
        importScanProgress.removeValue(forKey: batchID)
        scanTasks.removeValue(forKey: batchID)
    }

    public func retryImportScan(_ batchID: ImportBatchID) async throws -> ImportBatchID {
        guard let batch = importBatches.first(where: { $0.id == batchID }), let rootID = batch.storageRootID else { throw DatabaseError.notFound("Storage root for import batch") }
        guard batch.status != .scanning else { throw DatabaseError.invalidOperation("This import batch is already scanning.") }
        let folderURL = batch.sourceDescription.map(URL.init(fileURLWithPath:))
        return try await startImportScan(rootID: rootID, folderURL: folderURL)
    }

    public func addLocation(_ draft: NewPhysicalLocation, expectedInstallationID: UUID? = nil) async throws -> PhysicalLocation {
        try await withCatalogueUse { database, context in
            try validateInstallation(expectedInstallationID)
            let location = try await database.createLocation(draft)
            try await self.reload(using: context)
            return location
        }
    }

    public func renameLocation(_ id: PhysicalLocationID, to name: String) async throws {
        try await editCatalogue { database in
            try await database.renameLocation(id, to: name)
        }
    }

    public func moveLocation(_ id: PhysicalLocationID, under parentID: PhysicalLocationID?) async throws {
        try await editCatalogue { database in
            try await database.moveLocation(id, under: parentID)
        }
    }

    public func deleteLocation(_ id: PhysicalLocationID) async throws {
        try await editCatalogue { database in
            try await database.deleteLocation(id)
        }
    }

    public func addBoxSet(_ draft: NewBoxSet) async throws {
        try await editCatalogue { database in
            _ = try await database.createBoxSet(draft)
        }
    }

    public func dismissError() {
        errorMessage = nil
    }

    public func presentError(_ error: Error) {
        errorMessage = error.localizedDescription
    }

    private func catalogueDidReplace() {
        catalogueInstallationID = UUID()
        publicationSchedule.invalidatePublication()
        if permitsBackgroundServices {
            UserDefaults.standard.set(true, forKey: snapshotPublicationInvalidatedKey)
        }
        scheduleSnapshotPublication()
    }

    private func loadSnapshotDestination() {
        guard let destination = resolvedSnapshotDestination() else { return }
        snapshotDestinationPath = destination.path
        if UserDefaults.standard.object(forKey: lastPublishedRevisionKey) != nil {
            let revision = Int64(UserDefaults.standard.integer(forKey: lastPublishedRevisionKey))
            lastPublishedRevision = revision
            publicationSchedule.markPublished(revision)
        }
        if UserDefaults.standard.bool(forKey: snapshotPublicationInvalidatedKey) {
            publicationSchedule.invalidatePublication()
        }
        lastPublishedAt = UserDefaults.standard.object(forKey: lastPublishedAtKey) as? Date
        lastSnapshotPublishFailure = UserDefaults.standard.string(forKey: lastSnapshotPublishFailureKey)
        snapshotPublishStatus = "Ready to publish"
        masterBackupStatus = "Ready to back up master database"
    }

    private func resolvedSnapshotDestination() -> URL? {
        if let snapshotFixtureDestination { return snapshotFixtureDestination }
        guard permitsBackgroundServices else { return nil }
        guard let bookmark = UserDefaults.standard.data(forKey: snapshotDestinationBookmarkKey) else { return nil }
        var stale = false
        return try? URL(resolvingBookmarkData: bookmark, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &stale)
    }

    private func scheduleSnapshotPublication() {
        guard permitsBackgroundServices else { return }
        guard resolvedSnapshotDestination() != nil else { return }
        snapshotPublishTask?.cancel()
        isSnapshotPublishPending = true
        snapshotPublishTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, let self else { return }
            do { if self.publicationSchedule.needsPublication { try await self.publishSnapshotNow() } else { self.isSnapshotPublishPending = false } }
            catch { self.recordSnapshotPublishFailure(error, prefix: "Automatic publish failed") }
        }
    }

    private func scheduleDailyMasterBackupIfNeeded(for revision: Int64) {
        guard permitsBackgroundServices else { return }
        guard resolvedSnapshotDestination() != nil else { return }
        let lastRevision = Int64(UserDefaults.standard.integer(forKey: lastMasterBackupRevisionKey))
        let lastBackup = UserDefaults.standard.object(forKey: lastMasterBackupAtKey) as? Date
        guard lastBackup == nil || !Calendar.current.isDateInToday(lastBackup!) else { return }
        guard lastBackup == nil || lastRevision != revision else { return }
        guard scheduledDailyBackupRevision != revision else { return }
        scheduledDailyBackupRevision = revision
        dailyMasterBackupTask = Task { [weak self] in
            guard let self else { return }
            do {
                try await self.createMasterBackupNow()
            } catch {
                self.masterBackupStatus = "Automatic daily backup failed: \(error.localizedDescription)"
            }
            if self.scheduledDailyBackupRevision == revision {
                self.scheduledDailyBackupRevision = nil
            }
        }
    }

    private func recordSnapshotPublishFailure(_ error: Error, prefix: String) {
        isSnapshotPublishPending = false
        let message = "\(prefix): \(error.localizedDescription)"
        snapshotPublishStatus = message
        lastSnapshotPublishFailure = message
        UserDefaults.standard.set(message, forKey: lastSnapshotPublishFailureKey)
    }

    private func applicationSupportDirectory() throws -> URL {
        if !permitsBackgroundServices {
            guard let recoveryFixtureDirectory else { throw DatabaseError.invalidOperation("Fixture recovery directory is not configured.") }
            return recoveryFixtureDirectory
        }
        let base = try FileManager.default.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        let directory = base.appending(path: "MusicLibrary", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }

    private func createLocalRecoveryArchive(reason: String, using context: CatalogueAdmission.Context) async throws -> URL {
        let directory = try applicationSupportDirectory()
            .appending(path: "Recovery", directoryHint: .isDirectory)
            .appending(path: "CatalogueArchives", directoryHint: .isDirectory)
            .appending(path: reason, directoryHint: .isDirectory)
        return try await writeCompleteCatalogueArchive(to: directory, using: context)
    }

    /// Explicit export calls this after acquiring its transfer queue turn.
    private func captureCompleteCatalogueArchive(
        to directory: URL, beforeCapture: @MainActor () async -> Void
    ) async throws -> URL {
        guard isReady else { throw DatabaseError.notFound("Ready catalogue") }
        return try await catalogueAdmission.withMaintenance { context in
            try await self.writeCompleteCatalogueArchive(to: directory, using: context, beforeCapture: beforeCapture)
        }
    }

    private func writeCompleteCatalogueArchive(
        to directory: URL, using context: CatalogueAdmission.Context, beforeCapture: @MainActor () async -> Void = {}
    ) async throws -> URL {
        try await withCatalogueUse(using: context) { database, _ in
            guard let managedArtworkStore else { throw DatabaseError.notFound("Managed artwork storage") }
            await beforeCapture()
            return try await CompleteCatalogueArchive.create(
                database: database,
                managedArtworkDirectory: managedArtworkStore.directory,
                in: directory
            )
        }
    }

    private func closeDatabaseForReplacement() async throws {
        guard let database else { throw DatabaseError.notFound("Catalogue database") }
        try await database.checkpointAndCloseForReplacement()
        self.database = nil
    }

    private func removeRecoverySidecars(for databaseURL: URL) throws {
        for suffix in ["-wal", "-shm"] {
            let url = URL(fileURLWithPath: databaseURL.path + suffix)
            if FileManager.default.fileExists(atPath: url.path) { try FileManager.default.removeItem(at: url) }
        }
    }

    private func refreshImportBatches(using database: MusicDatabase) async {
        importBatches = (try? await database.importBatches()) ?? importBatches
    }

    private func makeSecurityScopedBookmark(for url: URL) throws -> Data {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard accessed else { throw DatabaseError.invalidOperation("Permission to access the selected folder was not available.") }
        return try url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    private func resolveSecurityScopedBookmark(_ root: StorageRoot, measureLocality: Bool = false) -> (status: StorageRootStatus, url: URL?, refreshedBookmarkData: Data?, bookmarkNeedsRefresh: Bool, locality: StorageRootLocality) {
        guard let bookmarkData = root.bookmarkData else { return (.permissionRequired, nil, nil, false, .unknown) }
        // Resolving a bookmark for an unmounted SMB volume makes macOS show its own
        // connection dialog. Check the volume mount point first so an offline NAS is
        // simply reported as offline and never blocks the application at launch.
        if isUnmountedVolumePath(root.lastKnownPath) {
            return (.offline, nil, nil, false, .unknown)
        }
        var isStale = false
        do {
            let url = try URL(resolvingBookmarkData: bookmarkData, options: [.withSecurityScope], relativeTo: nil, bookmarkDataIsStale: &isStale)
            let accessed = url.startAccessingSecurityScopedResource()
            defer { if accessed { url.stopAccessingSecurityScopedResource() } }
            guard accessed else { return (.permissionRequired, nil, nil, isStale, .unknown) }
            guard FileManager.default.fileExists(atPath: url.path) else { return (.offline, url, nil, isStale, .unknown) }
            let refreshed = isStale ? try? url.bookmarkData(options: [.withSecurityScope], includingResourceValuesForKeys: nil, relativeTo: nil) : nil
            // Read the registered folder's volume only while its existing permission
            // is active. Browsing cards never probes folders or individual media.
            return (.available, url, refreshed, isStale && refreshed == nil, measureLocality ? StorageRootLocalityProbe.measure(at: url) : .unknown)
        } catch {
            return (.permissionRequired, nil, nil, false, .unknown)
        }
    }

    private func isUnmountedVolumePath(_ path: String) -> Bool {
        let components = URL(fileURLWithPath: path).pathComponents
        guard components.count >= 3, components[1] == "Volumes" else { return false }
        let volumeURL = URL(fileURLWithPath: "/Volumes", isDirectory: true).appending(path: components[2], directoryHint: .isDirectory)
        return !FileManager.default.fileExists(atPath: volumeURL.path)
    }
}
