import SwiftUI
import MusicReadOnlyClient

public struct PadLibraryView: View {
    private enum FolderSelection {
        case snapshotSource
        case playbackRoot(String)
    }

    @Environment(\.scenePhase) private var scenePhase
    @State private var snapshotStatus = "No verified snapshot loaded"
    @State private var localSnapshotUpdatedAt: Date?
    @State private var updateAvailable = false
    @State private var catalogue: ReadOnlyCatalogue?
    @StateObject private var playback = CompanionPlaybackController()
    @State private var searchText = ""
    @State private var mappings: [SMBRootMapping] = []
    @State private var playbackRoots: [String: SMBRootAvailability] = [:]
    @State private var playbackRootCheck: Task<Void, Never>?
    @State private var sourceDirectory: URL?
    @State private var favouriteAlbumIDs: Set<String> = []
    @State private var recentlyPlayedAlbumIDs: [String] = []
    @State private var playCountsByAlbumID: [String: Int] = [:]
    @State private var resumePositionsByTrackID: [String: TimeInterval] = [:]
    @State private var showsFavouritesOnly = false
    @State private var showsClearPlaybackActivityConfirmation = false
    @State private var showsClearFavouritesConfirmation = false
    @State private var isChoosingFolder = false
    @State private var folderSelection: FolderSelection?
    @State private var message: String?
    @State private var isLoadingSnapshot = true
    @State private var snapshotRefresh: SnapshotRefresh
    @State private var sourceCheck: Task<Void, Never>?
    @State private var sourceUnavailable = false
    @State private var isSavingSnapshotSource = false
    private let client: SnapshotClient
    private let mappingStore: SMBRootMappingStore
    private let sourceStore: SnapshotSourceStore
    private let preferenceStore: CompanionPreferenceStore
    private let snapshotDirectory: URL

    public init(snapshotDirectory: URL, mappingStoreURL: URL, sourceStoreURL: URL? = nil, preferenceStoreURL: URL? = nil) {
        self.snapshotDirectory = snapshotDirectory
        client = SnapshotClient(cacheDirectory: snapshotDirectory)
        _snapshotRefresh = State(initialValue: SnapshotRefresh(cacheDirectory: snapshotDirectory))
        mappingStore = SMBRootMappingStore(url: mappingStoreURL)
        sourceStore = SnapshotSourceStore(url: sourceStoreURL ?? mappingStoreURL.deletingLastPathComponent().appending(path: "snapshot-source.bookmark"))
        preferenceStore = CompanionPreferenceStore(url: preferenceStoreURL ?? mappingStoreURL.deletingLastPathComponent().appending(path: "companion-preferences.json"))
    }

    public var body: some View {
        NavigationStack {
            List {
                Section("Catalogue") {
                    Text(snapshotStatus)
                    Text("Read-only companion").foregroundStyle(.secondary)
                    if let localSnapshotUpdatedAt {
                        Text("Last verified refresh \(localSnapshotUpdatedAt.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let sourceDirectory {
                        Text(sourceDirectory.path).font(.caption).foregroundStyle(.secondary)
                    } else if sourceUnavailable {
                        Text("The saved sharing folder is unavailable. Reconnect and retry, or choose the folder again.")
                            .font(.caption).foregroundStyle(.secondary)
                        Button("Retry Sharing Folder") { checkForNewerSource() }
                            .disabled(sourceCheck != nil || isSavingSnapshotSource)
                    } else {
                        Text("Choose the published snapshot folder to refresh.").font(.caption).foregroundStyle(.secondary)
                    }
                    Button("Choose snapshot source") { chooseFolder(for: .snapshotSource) }
                        .disabled(isLoadingSnapshot || snapshotRefresh.isRefreshing || isSavingSnapshotSource)
                    Button("Refresh snapshot") { refreshSnapshot() }
                        .disabled(sourceDirectory == nil || isLoadingSnapshot || snapshotRefresh.isRefreshing || isSavingSnapshotSource)
                    if isLoadingSnapshot {
                        ProgressView("Opening local snapshot…")
                    } else if snapshotRefresh.isRefreshing {
                        ProgressView("Refreshing snapshot…")
                    } else if isSavingSnapshotSource || (sourceDirectory == nil && sourceCheck != nil) {
                        ProgressView("Opening sharing folder…")
                    } else if updateAvailable {
                        Text("A newer published snapshot is available.").font(.caption).foregroundStyle(.orange)
                    }
                }
                Section("This iPad") {
                    LabeledContent("Favourites", value: String(favouriteAlbumIDs.count))
                    LabeledContent("Recently played", value: String(recentlyPlayedAlbumIDs.count))
                    LabeledContent("Albums with local play counts", value: String(playCountsByAlbumID.count))
                    LabeledContent("Saved track positions", value: String(resumePositionsByTrackID.count))
                    Text("These preferences remain on this iPad and are never sent to the Mac catalogue.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Albums") {
                    if let catalogue {
                        Text("Revision \(catalogue.catalogueRevision) · \(catalogue.albums.count) albums").font(.caption).foregroundStyle(.secondary)
                        if !recentlyPlayedAlbums.isEmpty {
                            HStack {
                                Text("Recently played").font(.caption).foregroundStyle(.secondary)
                                Spacer()
                                Button("Clear") { clearRecentlyPlayed() }.font(.caption)
                            }
                            ForEach(recentlyPlayedAlbums) { album in
                                albumLink(album)
                            }
                            Divider()
                        }
                        if recentlyPlayedAlbums.isEmpty && listedAlbums.isEmpty {
                            Text("No albums match your search.").foregroundStyle(.secondary)
                        }
                        if !listedAlbums.isEmpty {
                            if !recentlyPlayedAlbums.isEmpty {
                                Text("All albums").font(.caption).foregroundStyle(.secondary)
                            }
                            ForEach(listedAlbums) { album in
                                albumLink(album)
                            }
                        }
                    } else {
                        Text("Refresh a verified snapshot to browse albums.").foregroundStyle(.secondary)
                    }
                }
                playbackFolderSection
            }
            .navigationTitle("Music Library")
            .searchable(text: $searchText, prompt: "Search title, edition, catalogue number")
            .toolbar {
                Toggle("Favourites only", isOn: $showsFavouritesOnly)
                Menu("Local data") {
                    Button("Clear Local Favourites…", role: .destructive) {
                        showsClearFavouritesConfirmation = true
                    }
                    Button("Clear Local Playback Activity…", role: .destructive) {
                        showsClearPlaybackActivityConfirmation = true
                    }
                }
            }
            .task { if isLoadingSnapshot { await loadState() } }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    checkForNewerSource()
                    if playbackRootCheck == nil { checkPlaybackRoots() }
                }
                else { persistCurrentResumePosition() }
            }
            .fileImporter(isPresented: $isChoosingFolder, allowedContentTypes: [.folder]) { result in
                let selection = folderSelection
                folderSelection = nil
                switch selection {
                case .snapshotSource: selectSnapshotSource(result)
                case .playbackRoot(let id): selectSMBRoot(result, rootID: id)
                case nil: break
                }
            }
            .alert("Music Library", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
                Button("OK", role: .cancel) { message = nil }
            } message: { Text(message ?? "") }
            .alert("Playback", isPresented: Binding(get: { playback.errorMessage != nil }, set: { if !$0 { playback.dismissError() } })) {
                Button("OK", role: .cancel) { playback.dismissError() }
            } message: { Text(playback.errorMessage ?? "") }
            .confirmationDialog("Clear local playback activity?", isPresented: $showsClearPlaybackActivityConfirmation, titleVisibility: .visible) {
                Button("Clear Recently Played, Counts, and Resume", role: .destructive) { clearPlaybackActivity() }
            } message: {
                Text("This affects only this iPad. Favourites, snapshots, SMB mappings, and the Mac catalogue will remain unchanged.")
            }
            .confirmationDialog("Clear local favourites?", isPresented: $showsClearFavouritesConfirmation, titleVisibility: .visible) {
                Button("Clear Favourites", role: .destructive) { clearFavourites() }
            } message: {
                Text("This affects only this iPad. Playback activity, snapshots, SMB mappings, and the Mac catalogue will remain unchanged.")
            }
        }
        .onReceive(playback.playbackEnded) { end in
            switch end {
            case .completed(let trackID):
                setResumePosition(nil, for: trackID)
            case .interrupted(let trackID, let position):
                if let position { setResumePosition(position, for: trackID) }
                if playbackRootCheck == nil { checkPlaybackRoots() }
            }
        }
    }

    private var playbackFolderSection: some View {
        let roots = catalogue?.playbackRoots ?? []
        let rootIDs = Set(roots.map(\.id))
        let mappingsByID = Dictionary(mappings.map { ($0.publishedRootID, $0) }, uniquingKeysWith: { first, _ in first })
        let names = Dictionary(grouping: roots.compactMap(\.displayName), by: { $0.lowercased() })

        return Section("Playback Folders") {
            if roots.isEmpty {
                Text(catalogue == nil
                     ? "Refresh the shared catalogue to see its playback folders."
                     : "This snapshot has no playback folders.")
                    .foregroundStyle(.secondary)
            }
            ForEach(roots) { root in
                let duplicateName = (names[root.displayName?.lowercased() ?? ""]?.count ?? 0) > 1
                playbackFolderRow(root, mapping: mappingsByID[root.id], duplicateName: duplicateName)
            }
            ForEach(mappings.filter { !rootIDs.contains($0.publishedRootID) }, id: \.publishedRootID) { mapping in
                VStack(alignment: .leading, spacing: 4) {
                    Text(mapping.localURL.lastPathComponent)
                    Text("Saved mapping outside this snapshot").font(.caption).foregroundStyle(.secondary)
                }
                .swipeActions(allowsFullSwipe: false) {
                    Button("Remove Mapping", role: .destructive) { removeMapping(mapping.publishedRootID) }
                }
            }
            if !mappings.isEmpty {
                Button("Check Playback Folders") { checkPlaybackRoots() }
                    .disabled(playbackRootCheck != nil)
                if playbackRootCheck != nil { ProgressView("Checking playback folders…") }
            }
        }
    }

    private func playbackFolderRow(_ root: ReadOnlyPlaybackRoot, mapping: SMBRootMapping?, duplicateName: Bool) -> some View {
        let suffix = String(root.id.prefix(8))
        let title = root.displayName ?? "Playback Folder \(suffix)"
        let label = duplicateName ? "\(title) · \(suffix)" : title
        return HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(label)
                if let mapping {
                    let localName = mapping.localURL.lastPathComponent
                    if localName != title { Text(localName).font(.caption).foregroundStyle(.secondary) }
                    Text(playbackRootStatus(root.id)).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button(mapping == nil ? "Choose Folder…" : "Change Folder…") {
                chooseFolder(for: .playbackRoot(root.id))
            }
            .buttonStyle(.borderless)
            .accessibilityLabel(mapping == nil ? "Choose a folder for \(label)" : "Change the folder for \(label)")
        }
        .swipeActions(allowsFullSwipe: false) {
            if mapping != nil {
                Button("Remove Mapping", role: .destructive) { removeMapping(root.id) }
            }
        }
    }

    private func loadState() async {
        mappings = (try? mappingStore.mappings()) ?? []
        checkPlaybackRoots(reset: true)
        do { favouriteAlbumIDs = try preferenceStore.favouriteAlbumIDs() }
        catch { message = "Could not load device-local favourites: \(error.localizedDescription)" }
        do { recentlyPlayedAlbumIDs = try preferenceStore.recentlyPlayedAlbumIDs() }
        catch { message = "Could not load device-local play history: \(error.localizedDescription)" }
        do { playCountsByAlbumID = try preferenceStore.playCountsByAlbumID() }
        catch { message = "Could not load device-local play counts: \(error.localizedDescription)" }
        resumePositionsByTrackID = (try? preferenceStore.resumePositions()) ?? [:]

        let cache = snapshotDirectory
        let local = await Task.detached(priority: .userInitiated) {
            let client = SnapshotClient(cacheDirectory: cache)
            return (catalogue: try client.localCatalogue(), verifiedAt: try? client.localManifestModificationDate())
        }.result
        guard !Task.isCancelled else { return }
        isLoadingSnapshot = false
        switch local {
        case .success(let snapshot):
            catalogue = snapshot.catalogue
            localSnapshotUpdatedAt = snapshot.verifiedAt
            updateSnapshotStatus()
        case .failure(let error):
            catalogue = nil
            localSnapshotUpdatedAt = nil
            snapshotStatus = "Verified cache could not be opened"
            message = "The local snapshot is not usable: \(error.localizedDescription)"
        }
        checkForNewerSource()
    }

    private func selectSnapshotSource(_ result: Result<URL, Error>) {
        guard !snapshotRefresh.isRefreshing, !isSavingSnapshotSource else { return }
        do {
            let directory = try result.get()
            cancelSourceCheck()
            isSavingSnapshotSource = true
            let store = sourceStore
            Task {
                let saved = await Task.detached(priority: .userInitiated) {
                    try store.set(selectedDirectory: directory)
                }.result
                isSavingSnapshotSource = false
                switch saved {
                case .success:
                    sourceDirectory = directory
                    sourceUnavailable = false
                    updateAvailable = false
                    updateSnapshotStatus()
                    message = "Snapshot source saved. Refresh when ready."
                case .failure(let error):
                    message = "Could not save snapshot source: \(error.localizedDescription)"
                }
                checkForNewerSource()
            }
        } catch { message = "Could not save snapshot source: \(error.localizedDescription)" }
    }

    private func updateSnapshotStatus() {
        guard catalogue != nil else {
            snapshotStatus = "No verified snapshot loaded"
            return
        }
        if let sourceDirectory, client.localSnapshotMatchesSource(sourceDirectory) == false {
            snapshotStatus = "Showing the previous folder’s verified snapshot"
        } else {
            snapshotStatus = "Verified local snapshot available"
        }
    }

    private func chooseFolder(for selection: FolderSelection) {
        folderSelection = selection
        isChoosingFolder = true
    }

    private func selectSMBRoot(_ result: Result<URL, Error>, rootID: String) {
        do {
            let directory = try result.get()
            guard catalogue?.playbackRoots.contains(where: { $0.id == rootID }) == true else {
                message = "The selected playback folder is no longer listed. Choose a folder from the current snapshot."
                return
            }
            try mappingStore.set(publishedRootID: rootID, selectedDirectory: directory)
            mappings = try mappingStore.mappings()
            checkPlaybackRoots(reset: true)
        } catch { message = "Could not save SMB root: \(error.localizedDescription)" }
    }

    private func refreshSnapshot() {
        guard let sourceDirectory, !isLoadingSnapshot, !snapshotRefresh.isRefreshing, !isSavingSnapshotSource else { return }
        cancelSourceCheck()
        snapshotRefresh.start(from: sourceDirectory) { result in
            switch result {
            case .success(let snapshot):
                if let verified = snapshot.catalogue {
                    catalogue = verified
                    localSnapshotUpdatedAt = snapshot.verifiedAt
                }
                updateSnapshotStatus()
                message = snapshot.updated ? "Snapshot updated." : "Already using the latest verified snapshot."
                updateAvailable = false
                checkForNewerSource()
            case .failure(let error):
                let fallback = catalogue == nil ? "" : " The previous verified snapshot is still available."
                message = "Snapshot refresh failed. \(error.localizedDescription)\(fallback)"
            }
        }
    }

    private func removeMapping(_ rootID: String) {
        do {
            try mappingStore.remove(publishedRootID: rootID)
            mappings = try mappingStore.mappings()
            checkPlaybackRoots(reset: true)
        } catch { message = "Could not remove SMB root: \(error.localizedDescription)" }
    }

    private func playbackRootStatus(_ id: String) -> String {
        switch playbackRoots[id] {
        case .available: "Available"
        case .offline: "Offline · Reconnect or choose the folder again"
        case .checking, nil: "Checking…"
        }
    }

    private func checkPlaybackRoots(reset: Bool = false) {
        playbackRootCheck?.cancel()
        playbackRootCheck = nil
        if reset {
            playbackRoots = Dictionary(mappings.map { ($0.publishedRootID, .checking) }, uniquingKeysWith: { first, _ in first })
        }
        guard !mappings.isEmpty else { return }
        let savedMappings = mappings
        playbackRootCheck = Task {
            let roots = await Task.detached(priority: .utility) {
                SMBRootMapping.checkAvailability(of: savedMappings)
            }.value
            guard !Task.isCancelled else { return }
            playbackRoots = roots
            playbackRootCheck = nil
        }
    }

    private func checkForNewerSource() {
        guard !isLoadingSnapshot, !snapshotRefresh.isRefreshing, !isSavingSnapshotSource, sourceCheck == nil else { return }
        let cache = snapshotDirectory
        let store = sourceStore
        sourceCheck = Task {
            defer { if !Task.isCancelled { sourceCheck = nil } }
            let selection = await Task.detached(priority: .utility) { try store.selectedDirectory() }.result
            guard !Task.isCancelled else { return }
            switch selection {
            case .success(let directory):
                if sourceDirectory != directory { updateAvailable = false }
                sourceDirectory = directory
                sourceUnavailable = false
            case .failure:
                sourceDirectory = nil
                sourceUnavailable = true
                updateAvailable = false
            }
            updateSnapshotStatus()
            guard let sourceDirectory else { return }
            let newer = await Task.detached(priority: .utility) {
                let access = sourceDirectory.startAccessingSecurityScopedResource()
                defer { if access { sourceDirectory.stopAccessingSecurityScopedResource() } }
                let client = SnapshotClient(cacheDirectory: cache)
                return (try? client.sourceManifestIsNewer(from: sourceDirectory)) ?? false
            }.value
            guard !Task.isCancelled else { return }
            updateAvailable = newer
        }
    }

    private func cancelSourceCheck() {
        sourceCheck?.cancel()
        sourceCheck = nil
    }

    private var filteredAlbums: [ReadOnlyAlbum] {
        guard let catalogue else { return [] }
        return catalogue.albums.filter { $0.matches(searchText) && (!showsFavouritesOnly || favouriteAlbumIDs.contains($0.id)) }
    }

    private var recentlyPlayedAlbums: [ReadOnlyAlbum] {
        guard let catalogue else { return [] }
        let albumsByID = Dictionary(uniqueKeysWithValues: catalogue.albums.map { ($0.id, $0) })
        return recentlyPlayedAlbumIDs.compactMap { albumsByID[$0] }.filter { $0.matches(searchText) && (!showsFavouritesOnly || favouriteAlbumIDs.contains($0.id)) }
    }

    private var listedAlbums: [ReadOnlyAlbum] {
        let recentIDs = Set(recentlyPlayedAlbums.map(\.id))
        return filteredAlbums.filter { !recentIDs.contains($0.id) }
    }

    @ViewBuilder private func albumLink(_ album: ReadOnlyAlbum) -> some View {
        NavigationLink {
            PadAlbumDetailView(
                album: album,
                mappings: mappings,
                playback: playback,
                isFavourite: favouriteAlbumIDs.contains(album.id),
                onSetFavourite: { setFavourite($0, for: album.id) },
                onPlayed: { recordPlayed(albumID: album.id) },
                resumePosition: { resumePositionsByTrackID[$0] },
                onSetResumePosition: { setResumePosition($1, for: $0) },
                checkedRoots: playbackRoots
            )
        } label: {
            PadAlbumRow(album: album, isFavourite: favouriteAlbumIDs.contains(album.id), playCount: playCountsByAlbumID[album.id] ?? 0)
        }
    }

    private func setFavourite(_ isFavourite: Bool, for albumID: String) {
        do {
            try preferenceStore.setFavourite(isFavourite, albumID: albumID)
            if isFavourite { favouriteAlbumIDs.insert(albumID) }
            else { favouriteAlbumIDs.remove(albumID) }
        } catch {
            message = "Could not save device-local favourite: \(error.localizedDescription)"
        }
    }

    private func recordPlayed(albumID: String) {
        do {
            try preferenceStore.recordPlayed(albumID: albumID)
            recentlyPlayedAlbumIDs.removeAll { $0 == albumID }
            recentlyPlayedAlbumIDs.insert(albumID, at: 0)
            playCountsByAlbumID[albumID] = (playCountsByAlbumID[albumID] ?? 0) + 1
        } catch {
            message = "Could not save device-local play history: \(error.localizedDescription)"
        }
    }

    private func clearRecentlyPlayed() {
        do {
            try preferenceStore.clearRecentlyPlayed()
            recentlyPlayedAlbumIDs = []
        } catch {
            message = "Could not clear device-local play history: \(error.localizedDescription)"
        }
    }

    private func clearPlaybackActivity() {
        do {
            try preferenceStore.clearPlaybackActivity()
            recentlyPlayedAlbumIDs = []
            playCountsByAlbumID = [:]
            resumePositionsByTrackID = [:]
        } catch {
            message = "Could not clear device-local playback activity: \(error.localizedDescription)"
        }
    }

    private func clearFavourites() {
        do {
            try preferenceStore.clearFavourites()
            favouriteAlbumIDs = []
            showsFavouritesOnly = false
        } catch {
            message = "Could not clear device-local favourites: \(error.localizedDescription)"
        }
    }

    private func setResumePosition(_ position: TimeInterval?, for trackID: String) {
        do {
            try preferenceStore.setResumePosition(position, for: trackID)
            if let position { resumePositionsByTrackID[trackID] = position }
            else { resumePositionsByTrackID.removeValue(forKey: trackID) }
        } catch {
            message = "Could not save device-local resume position: \(error.localizedDescription)"
        }
    }

    private func persistCurrentResumePosition() {
        guard let trackID = playback.currentTrackID, let position = playback.currentPosition else { return }
        setResumePosition(position, for: trackID)
    }
}

public struct PadAlbumRow: View {
    public let album: ReadOnlyAlbum
    public let isFavourite: Bool
    public let playCount: Int

    public init(album: ReadOnlyAlbum, isFavourite: Bool = false, playCount: Int = 0) { self.album = album; self.isFavourite = isFavourite; self.playCount = playCount }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(album.displayTitle)
                if isFavourite { Image(systemName: "star.fill").foregroundStyle(.yellow) }
            }
            HStack(spacing: 6) {
                if let releaseYear = album.releaseYear { Text(String(releaseYear)) }
                if let rating = album.rating { Text("\(rating)★") }
                if album.hasCD { Text("CD") }
                if album.hasDigital { Text("Digital") }
                if playCount > 0 { Text("\(playCount) play\(playCount == 1 ? "" : "s")") }
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }
}

public struct PadAlbumDetailView: View {
    public let album: ReadOnlyAlbum
    public let mappings: [SMBRootMapping]
    @ObservedObject public var playback: CompanionPlaybackController
    public let isFavourite: Bool
    public let onSetFavourite: (Bool) -> Void
    public let onPlayed: () -> Void
    public let resumePosition: (String) -> TimeInterval?
    public let onSetResumePosition: (String, TimeInterval?) -> Void
    private let checkedRoots: [String: SMBRootAvailability]?
    @State private var independentlyCheckedRoots: [String: SMBRootAvailability] = [:]

    public init(album: ReadOnlyAlbum, mappings: [SMBRootMapping] = [], playback: CompanionPlaybackController, isFavourite: Bool = false, onSetFavourite: @escaping (Bool) -> Void = { _ in }, onPlayed: @escaping () -> Void = {}, resumePosition: @escaping (String) -> TimeInterval? = { _ in nil }, onSetResumePosition: @escaping (String, TimeInterval?) -> Void = { _, _ in }, checkedRoots: [String: SMBRootAvailability]? = nil) {
        self.album = album
        self.mappings = mappings
        self.playback = playback
        self.isFavourite = isFavourite
        self.onSetFavourite = onSetFavourite
        self.onPlayed = onPlayed
        self.resumePosition = resumePosition
        self.onSetResumePosition = onSetResumePosition
        self.checkedRoots = checkedRoots
    }

    private var playbackRoots: [String: SMBRootAvailability] { checkedRoots ?? independentlyCheckedRoots }

    public var body: some View {
        List {
            if let title = playback.openingTitle {
                Section {
                    if playback.isCancellingOpening {
                        ProgressView("Finishing cancelled audio request…")
                    } else {
                        ProgressView("Opening \(title)…")
                        Button("Cancel Opening") { playback.cancelOpening() }
                    }
                }
            }
            Section("Edition") {
                LabeledContent("Title", value: album.title)
                if let editionLabel = album.editionLabel { LabeledContent("Edition", value: editionLabel) }
                if let releaseYear = album.releaseYear { LabeledContent("Release year", value: String(releaseYear)) }
                if let catalogueNumber = album.catalogueNumber { LabeledContent("Catalogue number", value: catalogueNumber) }
                if let rating = album.rating { LabeledContent("Rating", value: "\(rating) / 5") }
            }
            Section("Availability") {
                LabeledContent("CD", value: album.hasCD ? "Available" : "Not catalogued")
                LabeledContent("Digital", value: album.hasDigital ? "Available" : "Not catalogued")
            }
            if !album.discs.isEmpty {
                ForEach(album.discs) { disc in
                    Section(disc.title ?? "Disc \(disc.number)") {
                        ForEach(disc.tracks) { track in
                            let resolutions = track.assets.map { $0.resolve(using: playbackRoots) }
                            let ready = resolutions.first { if case .mapped = $0 { true } else { false } }
                            let canPause = playback.currentTrackID == track.id && playback.isPlaying
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text("\(track.number). \(track.title)")
                                    if let rating = track.rating { Text("\(rating)★").font(.caption).foregroundStyle(.secondary) }
                                    Spacer()
                                    Button(playbackLabel(for: track)) {
                                        playOrPause(track)
                                    }
                                    .disabled(!canPause && (ready == nil || playback.openingTitle != nil))
                                }
                                Text(assetStatus(ready ?? resolutions.first))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(album.displayTitle)
        .task(id: mappings) {
            guard checkedRoots == nil else { return }
            let savedMappings = mappings
            let roots = await Task.detached(priority: .utility) {
                SMBRootMapping.checkAvailability(of: savedMappings)
            }.value
            if !Task.isCancelled { independentlyCheckedRoots = roots }
        }
        .toolbar {
            Button(isFavourite ? "Remove Favourite" : "Add Favourite", systemImage: isFavourite ? "star.fill" : "star") {
                onSetFavourite(!isFavourite)
            }
        }
    }

    private func assetStatus(_ resolution: ReadOnlyAssetResolution?) -> String {
        guard let resolution else { return "No digital file catalogued" }
        return switch resolution {
        case .mapped: "Playback folder available"
        case .unmappedRoot: "SMB root is not mapped on this device"
        case .checkingRoot: "Checking playback folder…"
        case .offlineRoot: "Playback folder offline"
        case .unavailable(let state): "Digital file unavailable (\(state))"
        case .unsafeRelativePath: "Unsafe published path refused"
        }
    }

    private func playbackLabel(for track: ReadOnlyTrack) -> String {
        playback.currentTrackID == track.id && playback.isPlaying ? "Pause" : "Play"
    }

    private func playOrPause(_ track: ReadOnlyTrack) {
        if playback.currentTrackID == track.id {
            playback.togglePause()
            if !playback.isPlaying, let position = playback.currentPosition { onSetResumePosition(track.id, position) }
        } else {
            Task {
                if await playback.play(
                    track, roots: playbackRoots, resumingAt: resumePosition(track.id),
                    onReplaced: { id, position in
                        if let position { onSetResumePosition(id, position) }
                    }
                ) {
                    onPlayed()
                }
            }
        }
    }
}
