import SwiftUI
import MusicReadOnlyClient

private struct PadAlbumDestination: Hashable {
    let albumID: String
    var initialTrackID: String?
}

public struct PadLibraryView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage("MusicLibraryPad.albumLayout") private var layout: PadAlbumLayout = .automatic
    @State private var snapshotStatus = "No verified snapshot loaded"
    @State private var localSnapshotUpdatedAt: Date?
    @State private var updateAvailable = false
    @State private var catalogue: ReadOnlyCatalogue?
    @StateObject private var playback = CompanionPlaybackController()
    @State private var albumPath: [PadAlbumDestination] = []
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
    @State private var showsSettings = false
    @State private var sharingFeedback: String?
    @State private var message: String?
    @State private var isLoadingSnapshot = true
    @State private var snapshotRefresh: SnapshotRefresh
    @State private var coverLoader: PadCoverLoader
    @State private var coverGeneration = 0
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
        _coverLoader = State(initialValue: PadCoverLoader(cacheDirectory: snapshotDirectory))
        mappingStore = SMBRootMappingStore(url: mappingStoreURL)
        sourceStore = SnapshotSourceStore(url: sourceStoreURL ?? mappingStoreURL.deletingLastPathComponent().appending(path: "snapshot-source.bookmark"))
        preferenceStore = CompanionPreferenceStore(url: preferenceStoreURL ?? mappingStoreURL.deletingLastPathComponent().appending(path: "companion-preferences.json"))
    }

    public var body: some View {
        let settingsContent = settings
        NavigationStack(path: $albumPath) {
            Group {
                if let catalogue {
                    albumLibrary(catalogue)
                } else if isLoadingSnapshot {
                    ProgressView("Opening library…")
                } else {
                    ContentUnavailableView {
                        Label("Set Up Your Library", systemImage: "music.note.list")
                    } description: {
                        Text("Connect to the shared catalogue published from your Mac.")
                    } actions: {
                        Button("Open Settings") { showsSettings = true }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { playbackBar() }
            .navigationTitle("Albums")
            .navigationDestination(for: PadAlbumDestination.self) { destination in
                if let album = album(withID: destination.albumID) {
                    albumDetail(album, initialTrackID: destination.initialTrackID)
                } else {
                    ContentUnavailableView("Album Unavailable", systemImage: "music.note.list")
                        .safeAreaInset(edge: .bottom, spacing: 0) { playbackBar() }
                }
            }
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    if catalogue != nil {
                        Toggle(isOn: $showsFavouritesOnly) {
                            Label("Favourites Only", systemImage: showsFavouritesOnly ? "star.fill" : "star")
                        }
                        .toggleStyle(.button)
                        .labelStyle(.iconOnly)
                        Menu {
                            Picker("Album Layout", selection: $layout) {
                                ForEach(PadAlbumLayout.allCases, id: \.self) { option in
                                    Text(option.label).tag(option)
                                }
                            }
                        } label: {
                            Label("Album Layout", systemImage: usesGrid ? "square.grid.2x2" : "list.bullet")
                        }
                    }
                    Button("Settings", systemImage: "gearshape") { showsSettings = true }
                }
            }
        }
        .environment(\.padCoverContext, PadCoverContext(loader: coverLoader, generation: coverGeneration))
        .environment(\.padShowsPlaybackBar, true)
        #if os(iOS)
        .onReceive(playback.nowPlaying) { metadata in
            PadSystemNowPlaying.shared.update(metadata, for: playback)
            updateSystemArtwork(systemArtworkRequest)
            PadSystemNowPlaying.shared.updateTrackCommands(systemTrackNeighbors, for: playback)
        }
        .onReceive(playback.systemResumePositions) { setResumePosition($0.position, for: $0.trackID) }
        .onReceive(playback.systemTrackSteps) { stepFromSystem($0.direction, sessionID: $0.sessionID) }
        .onReceive(PadSystemNowPlaying.audioPlaybackInterruptions) { _ in playback.audioSessionWasInterrupted() }
        .onChange(of: systemTrackNeighbors) { _, neighbors in
            PadSystemNowPlaying.shared.updateTrackCommands(neighbors, for: playback)
        }
        .onChange(of: systemArtworkRequest) { _, request in
            updateSystemArtwork(request)
        }
        .onDisappear { PadSystemNowPlaying.shared.update(nil, for: playback) }
        #endif
        .task { if isLoadingSnapshot { await loadState() } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                checkForNewerSource()
                if playbackRootCheck == nil { checkPlaybackRoots() }
            } else {
                persistCurrentResumePosition()
            }
        }
        .sheet(isPresented: $showsSettings) { settingsContent }
        .alert("Music Library", isPresented: Binding(
            get: { !showsSettings && message != nil },
            set: { if !$0 && !showsSettings { message = nil } }
        )) {
            Button("OK", role: .cancel) { message = nil }
        } message: { Text(message ?? "") }
        .alert("Playback", isPresented: Binding(
            get: { !showsSettings && playback.errorMessage != nil },
            set: { if !$0 && !showsSettings { playback.dismissError() } }
        )) {
            Button("OK", role: .cancel) { playback.dismissError() }
        } message: { Text(playback.errorMessage ?? "") }
        .onReceive(playback.playbackEnding) { ending in
            switch ending.outcome {
            case .completed(let trackID):
                setResumePosition(nil, for: trackID)
                advanceAfterCompletion(trackID: trackID, ending: ending)
            case .interrupted(let trackID, let position):
                if let position { setResumePosition(position, for: trackID) }
                if playbackRootCheck == nil { checkPlaybackRoots() }
            }
        }
    }

    private func playbackBar(visibleAlbumID: String? = nil) -> some View {
        PadPlaybackBar(
            playback: playback,
            visibleAlbumID: visibleAlbumID,
            catalogueAlbum: album(withID:),
            playbackRoots: playbackRoots,
            onOpenAlbum: { albumID in
                guard album(withID: albumID) != nil else { return }
                let trackID = playback.currentAlbum?.id == albumID ? playback.currentTrackID : nil
                albumPath = [.init(albumID: albumID, initialTrackID: trackID)]
            },
            onPlayTrack: playFromBar,
            onSavePosition: { setResumePosition($1, for: $0) }
        )
    }

    private func playFromBar(_ track: ReadOnlyTrack, album: ReadOnlyAlbum) {
        guard playback.currentAlbum?.id == album.id, let sessionID = playback.activeSessionID else { return }
        Task {
            await startTrack(track, album: album, resumingAt: resumePositionsByTrackID[track.id], replacingSessionID: sessionID)
        }
    }

    #if os(iOS)
    private var systemArtworkRequest: PadSystemArtworkRequest? {
        guard let sessionID = playback.activeSessionID else { return nil }
        let reference = playback.currentAlbum.flatMap { album(withID: $0.id)?.coverThumbnail }
        return .init(sessionID: sessionID, reference: reference, generation: coverGeneration)
    }

    private func updateSystemArtwork(_ request: PadSystemArtworkRequest?) {
        guard let request else { return }
        PadSystemNowPlaying.shared.loadArtwork(request, using: coverLoader, for: playback)
    }
    #endif

    private var systemTrackNeighbors: CompanionDiscNeighbors? {
        guard playback.openingTitle == nil, let trackID = playback.currentTrackID,
              let albumID = playback.currentAlbum?.id, let album = album(withID: albumID) else { return nil }
        return CompanionDiscNeighbors(album: album, trackID: trackID, roots: playbackRoots)
    }

    private func stepFromSystem(_ direction: CompanionTrackDirection, sessionID: UUID) {
        guard playback.activeSessionID == sessionID, let neighbors = systemTrackNeighbors,
              let albumID = playback.currentAlbum?.id, let album = album(withID: albumID) else { return }
        let track = switch direction {
        case .previous: neighbors.previous
        case .next: neighbors.next
        }
        if let track { playFromBar(track, album: album) }
    }

    private func advanceAfterCompletion(trackID: String, ending: CompanionPlaybackEnding) {
        guard let albumID = ending.albumID, let continuationID = ending.continuationID else { return }
        Task {
            guard let album = album(withID: albumID),
                  let next = CompanionDiscNeighbors(album: album, trackID: trackID, roots: playbackRoots).next else { return }
            await startTrack(next, album: album, resumingAt: nil, afterCompletion: continuationID)
        }
    }

    private func startTrack(
        _ track: ReadOnlyTrack, album: ReadOnlyAlbum, resumingAt position: TimeInterval?,
        afterCompletion continuationID: UUID? = nil, replacingSessionID: UUID? = nil
    ) async {
        if await playback.play(
            track, album: .init(id: album.id, title: album.displayTitle),
            roots: playbackRoots, resumingAt: position, afterCompletion: continuationID,
            replacingSessionID: replacingSessionID,
            onReplaced: { id, position in
                if let position { setResumePosition(position, for: id) }
            }
        ) {
            recordPlayed(albumID: album.id)
        }
    }

    private func album(withID id: String) -> ReadOnlyAlbum? {
        catalogue?.albums.first { $0.id == id }
    }

    private var usesGrid: Bool {
        layout.usesGrid(in: horizontalSizeClass, dynamicType: dynamicTypeSize)
    }

    private func albumLibrary(_ catalogue: ReadOnlyCatalogue) -> some View {
        let recent = recentlyPlayedAlbums
        let recentIDs = Set(recent.map(\.id))
        let remaining = filteredAlbums.filter { !recentIDs.contains($0.id) }
        return Group {
            if usesGrid {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        albumUpdateStatus
                        if !recent.isEmpty {
                            PadAlbumGrid(albums: recent, heading: "Recently Played", link: albumTileLink)
                        }
                        if !remaining.isEmpty {
                            PadAlbumGrid(albums: remaining, heading: recent.isEmpty ? nil : "More Albums", link: albumTileLink)
                        } else if recent.isEmpty {
                            emptyAlbums(catalogue)
                                .frame(maxWidth: .infinity, minHeight: 220)
                        }
                    }
                    .frame(maxWidth: 1_120)
                    .padding(.horizontal, 24)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity)
                }
            } else {
                List {
                    albumUpdateStatus
                    if !recent.isEmpty {
                        Section("Recently Played") {
                            ForEach(recent) { album in albumLink(album) }
                        }
                    }
                    if !remaining.isEmpty {
                        Section {
                            ForEach(remaining) { album in albumLink(album) }
                        } header: {
                            if !recent.isEmpty { Text("More Albums") }
                        }
                    } else if recent.isEmpty {
                        emptyAlbums(catalogue)
                    }
                }
            }
        }
        .searchable(text: $searchText, prompt: "Album or artist")
    }

    @ViewBuilder private var albumUpdateStatus: some View {
        if snapshotRefresh.isRefreshing {
            ProgressView("Updating library…")
        } else if updateAvailable {
            Button(action: refreshSnapshot) {
                Label("Update Library", systemImage: "arrow.down.circle")
            }
            .accessibilityHint("Refreshes the shared catalogue from your Mac")
        }
    }

    @ViewBuilder private func emptyAlbums(_ catalogue: ReadOnlyCatalogue) -> some View {
        if catalogue.albums.isEmpty {
            ContentUnavailableView("No Albums", systemImage: "music.note.list")
        } else if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            ContentUnavailableView.search(text: searchText)
        } else {
            ContentUnavailableView("No Favourites", systemImage: "star")
        }
    }

    private var settings: some View {
        let sourceControlsDisabled = isLoadingSnapshot || snapshotRefresh.isRefreshing || isSavingSnapshotSource
        return PadSettingsView(
            sharing: .init(
                status: snapshotStatus, revision: catalogue?.catalogueRevision, verifiedAt: localSnapshotUpdatedAt,
                source: sourceDirectory, sourceUnavailable: sourceUnavailable, checkingSource: sourceCheck != nil,
                controlsDisabled: sourceControlsDisabled, progress: sharingProgress, updateAvailable: updateAvailable,
                feedback: sharingFeedback, retry: checkForNewerSource, refresh: refreshSnapshot, select: selectSnapshotSource
            ),
            folders: .init(
                roots: catalogue?.playbackRoots, mappings: mappings, availability: playbackRoots,
                checking: playbackRootCheck != nil, check: { checkPlaybackRoots() },
                select: selectSMBRoot, remove: removeMapping
            ),
            activity: .init(
                favourites: favouriteAlbumIDs.count, recent: recentlyPlayedAlbumIDs.count,
                playCounts: playCountsByAlbumID.count, resumePositions: resumePositionsByTrackID.count,
                clearFavourites: clearFavourites, clearRecent: clearRecentlyPlayed, clearPlayback: clearPlaybackActivity
            ),
            message: $message
        )
    }

    private var sharingProgress: String? {
        if isLoadingSnapshot { return "Opening local snapshot…" }
        if snapshotRefresh.isRefreshing { return "Refreshing snapshot…" }
        if isSavingSnapshotSource || (sourceDirectory == nil && sourceCheck != nil) { return "Opening sharing folder…" }
        return nil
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
            sharingFeedback = nil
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
                    sharingFeedback = "Sharing folder saved. Refresh to load its catalogue."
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
        sharingFeedback = nil
        cancelSourceCheck()
        snapshotRefresh.start(from: sourceDirectory) { result in
            switch result {
            case .success(let snapshot):
                if let verified = snapshot.catalogue {
                    catalogue = verified
                    localSnapshotUpdatedAt = snapshot.verifiedAt
                }
                if snapshot.updated { coverGeneration += 1 }
                updateSnapshotStatus()
                sharingFeedback = snapshot.updated ? "Snapshot updated." : "Already using the latest verified snapshot."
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

    private func albumTileLink(_ album: ReadOnlyAlbum) -> some View {
        albumLink(album, grid: true).buttonStyle(.plain)
    }

    private func albumLink(_ album: ReadOnlyAlbum, grid: Bool = false) -> some View {
        NavigationLink(value: PadAlbumDestination(albumID: album.id)) {
            let favourite = favouriteAlbumIDs.contains(album.id)
            let playCount = playCountsByAlbumID[album.id] ?? 0
            if grid {
                PadAlbumTile(album: album, isFavourite: favourite, playCount: playCount)
            } else {
                PadAlbumRow(album: album, isFavourite: favourite, playCount: playCount)
            }
        }
    }

    private func albumDetail(_ album: ReadOnlyAlbum, initialTrackID: String?) -> some View {
        PadAlbumDetailView(
            album: album,
            mappings: mappings,
            playback: playback,
            isFavourite: favouriteAlbumIDs.contains(album.id),
            onSetFavourite: { setFavourite($0, for: album.id) },
            onPlayed: { recordPlayed(albumID: album.id) },
            resumePosition: { resumePositionsByTrackID[$0] },
            onSetResumePosition: { setResumePosition($1, for: $0) },
            checkedRoots: playbackRoots,
            initialTrackID: initialTrackID
        )
        .safeAreaInset(edge: .bottom, spacing: 0) { playbackBar(visibleAlbumID: album.id) }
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
        HStack(spacing: 12) {
            PadAlbumCover(reference: album.coverThumbnail, size: 52)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(album.displayTitle)
                    if isFavourite { Image(systemName: "star.fill").foregroundStyle(.yellow) }
                }
                if let artist = album.albumArtist, !artist.isEmpty {
                    Text(artist).font(.subheadline).foregroundStyle(.secondary)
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
    private let initialTrackID: String?
    @Environment(\.padShowsPlaybackBar) private var showsPlaybackBar
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var independentlyCheckedRoots: [String: SMBRootAvailability] = [:]
    @State private var didScrollToInitialTrack = false

    public init(album: ReadOnlyAlbum, mappings: [SMBRootMapping] = [], playback: CompanionPlaybackController, isFavourite: Bool = false, onSetFavourite: @escaping (Bool) -> Void = { _ in }, onPlayed: @escaping () -> Void = {}, resumePosition: @escaping (String) -> TimeInterval? = { _ in nil }, onSetResumePosition: @escaping (String, TimeInterval?) -> Void = { _, _ in }, checkedRoots: [String: SMBRootAvailability]? = nil, initialTrackID: String? = nil) {
        self.album = album
        self.mappings = mappings
        self.playback = playback
        self.isFavourite = isFavourite
        self.onSetFavourite = onSetFavourite
        self.onPlayed = onPlayed
        self.resumePosition = resumePosition
        self.onSetResumePosition = onSetResumePosition
        self.checkedRoots = checkedRoots
        self.initialTrackID = initialTrackID
    }

    private var playbackRoots: [String: SMBRootAvailability] { checkedRoots ?? independentlyCheckedRoots }

    public var body: some View {
        ScrollViewReader { proxy in
            trackList
                .task {
                    guard !didScrollToInitialTrack, let initialTrackID, containsTrack(initialTrackID) else { return }
                    await Task.yield()
                    guard !Task.isCancelled else { return }
                    didScrollToInitialTrack = true
                    proxy.scrollTo(initialTrackID, anchor: .center)
                }
                .toolbar {
                    if let trackID = playback.currentTrackID, containsTrack(trackID) {
                        Button("Jump to Active Track", systemImage: "scope") {
                            withAnimation(reduceMotion ? nil : .easeInOut) {
                                proxy.scrollTo(trackID, anchor: .center)
                            }
                        }
                        .labelStyle(.iconOnly)
                    }
                    Button(isFavourite ? "Remove Favourite" : "Add Favourite", systemImage: isFavourite ? "star.fill" : "star") {
                        onSetFavourite(!isFavourite)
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
    }

    private func containsTrack(_ trackID: String) -> Bool {
        album.discs.contains { $0.tracks.contains { $0.id == trackID } }
    }

    private var trackList: some View {
        List {
            if !showsPlaybackBar, let title = playback.openingTitle {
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
                PadAlbumCover(reference: album.coverThumbnail, size: 144)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                LabeledContent("Title", value: album.title)
                if let artist = album.albumArtist, !artist.isEmpty { LabeledContent("Album Artist", value: artist) }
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
                        let firstTrack = disc.firstMappedTrack(using: playbackRoots)
                        let canPlayDisc = firstTrack != nil && playback.openingTitle == nil
                        Button {
                            if let firstTrack { startTrack(firstTrack, fromBeginning: true) }
                        } label: {
                            Label("Play Disc", systemImage: "play.fill")
                                .foregroundStyle(canPlayDisc ? Color.accentColor : Color.secondary)
                        }
                        .tint(canPlayDisc ? .accentColor : .secondary)
                        .accessibilityLabel("Play Disc \(disc.number)")
                        .disabled(!canPlayDisc)
                        ForEach(disc.tracks) { track in
                            trackRow(track)
                                .id(track.id)
                        }
                    }
                }
            }
        }
    }

    private func trackRow(_ track: ReadOnlyTrack) -> some View {
        let resolutions = track.assets.map { $0.resolve(using: playbackRoots) }
        let ready = resolutions.first { if case .mapped = $0 { true } else { false } }
        let isActive = playback.currentTrackID == track.id
        let savedTime = savedTimeLabel(for: track.id)
        let resumeTime = isActive ? nil : savedTime
        let canOpen = ready != nil && playback.openingTitle == nil

        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("\(track.number). \(track.title)")
                    .fontWeight(isActive ? .semibold : .regular)
                if let rating = track.rating { Text("\(rating)★").font(.caption).foregroundStyle(.secondary) }
                Spacer()
                Button {
                    playOrPause(track)
                } label: {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(playbackLabel(isActive: isActive, hasSavedPosition: savedTime != nil))
                        if let resumeTime {
                            Text(resumeTime)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(Color.secondary)
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(minWidth: 44, minHeight: 44, alignment: .trailing)
                    .contentShape(.rect)
                }
                .buttonStyle(.borderless)
                .accessibilityValue(resumeTime ?? "")
                .disabled(!isActive && !canOpen)
                if savedTime != nil {
                    Menu {
                        Button("Start Over", systemImage: "backward.end") {
                            startTrack(track, fromBeginning: true)
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .frame(width: 44, height: 44)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Playback options for \(track.title)")
                    .disabled(!canOpen)
                }
            }
            if isActive {
                Label(playback.isPlaying ? "Playing" : "Paused",
                      systemImage: playback.isPlaying ? "waveform" : "pause.fill")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
            }
            if !isActive || ready == nil {
                Text(assetStatus(ready ?? resolutions.first))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .listRowBackground(isActive ? Color.accentColor.opacity(0.10) : nil)
    }

    private func savedTimeLabel(for trackID: String) -> String? {
        guard let position = resumePosition(trackID), position > 0,
              let seconds = Int(exactly: position.rounded(.down)) else { return nil }
        let pattern: Duration.TimeFormatStyle.Pattern = seconds >= 3_600 ? .hourMinuteSecond : .minuteSecond
        return Duration.seconds(seconds).formatted(.time(pattern: pattern))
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

    private func playbackLabel(isActive: Bool, hasSavedPosition: Bool) -> LocalizedStringKey {
        if isActive { return playback.isPlaying ? "Pause" : "Resume" }
        return hasSavedPosition ? "Resume" : "Play"
    }

    private func playOrPause(_ track: ReadOnlyTrack) {
        if playback.currentTrackID == track.id {
            playback.togglePause { id, position in onSetResumePosition(id, position) }
        } else {
            startTrack(track)
        }
    }

    private func startTrack(_ track: ReadOnlyTrack, fromBeginning: Bool = false) {
        Task {
            if await playback.play(
                track, album: .init(id: album.id, title: album.displayTitle),
                roots: playbackRoots, resumingAt: fromBeginning ? nil : resumePosition(track.id),
                onReplaced: { id, position in
                    if fromBeginning && id == track.id { return }
                    if let position { onSetResumePosition(id, position) }
                }
            ) {
                if fromBeginning { onSetResumePosition(track.id, nil) }
                onPlayed()
            }
        }
    }
}
