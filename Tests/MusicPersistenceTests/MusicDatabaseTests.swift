import Foundation
import Testing
@testable import MusicDomain
@testable import MusicPersistence

@Suite("Music database")
struct MusicDatabaseTests {
    @Test("An explicitly closed catalogue actor refuses later work while its file is reopened")
    func closedConnectionRefusesWork() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "ClosedCatalogue-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Catalogue.sqlite")
        let database = try MusicDatabase(url: url)
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Saved"))
        try await database.checkpointAndCloseForReplacement()
        try await database.close()

        let closed = DatabaseError.invalidOperation("This catalogue connection is closed.")
        await #expect(throws: closed) { _ = try await database.albums() }
        await #expect(throws: closed) { _ = try await database.updateAlbum(album.id, with: .init(title: "Stale write")) }
        let backup = directory.appending(path: "Stale backup.sqlite")
        await #expect(throws: closed) { try await database.createConsistentBackup(at: backup) }
        #expect(!FileManager.default.fileExists(atPath: backup.path))

        let reopened = try MusicDatabase(url: url)
        #expect(try await reopened.album(id: album.id)?.title == "Saved")
        try await reopened.close()
    }

    @Test("Playback album lookup is batched, read-only and excludes deleted or unknown identities")
    func playbackAlbumIdentity() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let first = try await database.createAlbum(.init(title: "First"))
        let second = try await database.createAlbum(.init(title: "Second"))
        let firstDisc = try await database.createDisc(albumID: first.id)
        let secondDisc = try await database.createDisc(albumID: second.id)
        let firstTrack = try await database.createTrack(discID: firstDisc.id, draft: .init(title: "Same track title"))
        let secondTrack = try await database.createTrack(discID: secondDisc.id, draft: .init(title: "Same track title"))
        let revision = try await database.currentRevision()
        // More than one bind batch, without creating hundreds of unrelated records.
        let missing = (0..<405).map { _ in TrackID() }
        let identities = try await database.playbackAlbumIDs(trackIDs: missing + [secondTrack.id, firstTrack.id, secondTrack.id])
        #expect(identities == [firstTrack.id: first.id, secondTrack.id: second.id])
        #expect(try await database.playbackAlbumIDs(trackIDs: []).isEmpty)
        #expect(try await database.currentRevision() == revision)
        try await database.softDeleteAlbum(second.id)
        #expect(try await database.playbackAlbumIDs(trackIDs: [firstTrack.id, secondTrack.id]) == [firstTrack.id: first.id])
    }
    @Test("Browse summaries prefer ordered album artists and distinguish physical track lists from digital copies")
    func browseArtistsAndPhysicalTracks() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Physical edition", hasCD: true, isPhysicalLocationUnknown: true), in: nil, contributors: [
            .init(name: "Composer", role: .composer),
            .init(name: "First artist", role: .albumArtist, creditedName: "Display artist"),
            .init(name: "Second artist", role: .albumArtist)
        ])
        let disc = try await database.createDisc(albumID: album.id)
        _ = try await database.createTrack(discID: disc.id, draft: .init(title: "Catalogue track"))
        let sparse = try await database.createAlbum(.init(title: "No artist"))
        let revision = try await database.currentRevision()
        let summaries = try await database.albumBrowseSummaries()
        #expect(summaries[album.id]?.artist == "Display artist, Second artist")
        #expect(summaries[album.id]?.hasDigitalAssets == false)
        #expect(summaries[album.id]?.availability.status == DigitalAvailability.none)
        #expect(summaries[album.id]?.canPlay == false)
        #expect(summaries[sparse.id]?.artistDisplayName == "Artist not recorded")
        #expect(try await database.currentRevision() == revision)
        try await database.softDeleteAlbum(sparse.id)
        #expect(try await database.albumBrowseSummaries()[sparse.id] == nil)
    }
    @Test("Migration creates the latest schema")
    func migrationCreatesSchema() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        #expect(try await database.schemaVersion() == 17)
        #expect(try await database.currentRevision() == 0)
    }

    @Test("Creating an album persists it and increments the revision")
    func albumCreation() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Kind of Blue", editionLabel: "Japan version", releaseYear: 1980, hasCD: true))
        let loaded = try await database.album(id: album.id)
        #expect(loaded?.displayTitle == "Kind of Blue — Japan version")
        #expect(loaded?.hasCD == true)
        #expect(try await database.currentRevision() == 1)
        let activity = try await database.recentCatalogueActivity()
        #expect(activity.map(\.revision) == [1])
    }

    @Test("A manually entered physical-only album persists location without digital assets")
    func manualPhysicalOnlyAlbum() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let location = try await database.createLocation(.init(name: "Shelf 4"))
        let album = try await database.createAlbum(.init(
            title: "Physical record",
            hasCD: true,
            physicalLocationID: location.id,
            physicalNote: "Box 3"
        ))
        let loaded = try #require(await database.album(id: album.id))
        #expect(loaded.hasCD)
        #expect(loaded.physicalLocationID == location.id)
        #expect(loaded.physicalNote == "Box 3")
        #expect(try await database.digitalAssetIDs(albumID: album.id).isEmpty)
    }

    @Test("Manual physical album creation links contributor roles atomically")
    func manualPhysicalAlbumWithContributors() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let location = try await database.createLocation(.init(name: "Music Room"))
        _ = try await database.createContributor(.init(name: "Glenn Gould"))

        let album = try await database.createAlbum(
            .init(
                title: "Goldberg Variations",
                releaseYear: 1981,
                labelName: "CBS",
                catalogueNumber: "IM 37779",
                barcode: "074643777928",
                mediaFormat: "CD",
                hasCD: true,
                physicalLocationID: location.id,
                physicalNote: "Upper shelf"
            ),
            in: nil,
            contributors: [
                .init(name: "Glenn Gould", role: .performer),
                .init(name: "Johann Sebastian Bach", role: .composer, creditedName: "J. S. Bach")
            ]
        )

        let credits = try await database.albumContributors(albumID: album.id)
        #expect(credits.map(\.contributor.name) == ["Johann Sebastian Bach", "Glenn Gould"])
        #expect(Set(credits.map(\.role)) == Set([.composer, .performer]))
        #expect(credits.first(where: { $0.role == .composer })?.creditedName == "J. S. Bach")
        #expect(try await database.contributors().filter { $0.name == "Glenn Gould" }.count == 1)
        #expect(try await database.currentRevision() == 3)
    }

    @Test("An invalid manual contributor leaves no partial album or contributor")
    func invalidManualContributorRollsBack() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()

        await #expect(throws: ValidationError.requiredField("Contributor name")) {
            try await database.createAlbum(
                .init(title: "Incomplete", hasCD: true, isPhysicalLocationUnknown: true),
                in: nil,
                contributors: [.init(name: "  ", role: .albumArtist)]
            )
        }
        #expect(try await database.albums().isEmpty)
        #expect(try await database.contributors().isEmpty)
        #expect(try await database.currentRevision() == 0)
    }

    @Test("Consistent master backup is readable while the source catalogue remains open")
    func consistentMasterBackup() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Backed up"))
        let backupURL = FileManager.default.temporaryDirectory.appending(path: "MusicDatabaseBackup-\(UUID().uuidString).sqlite")
        defer { try? FileManager.default.removeItem(at: backupURL) }

        try await database.createConsistentBackup(at: backupURL)

        let restored = try MusicDatabase(url: backupURL)
        try await restored.migrate()
        #expect(try await restored.albums().map(\.id) == [album.id])
        let sourceRevision = try await database.currentRevision()
        #expect(try await restored.currentRevision() == sourceRevision)
    }

    @Test("Adding an album to a box clears its direct location")
    func boxMembershipInheritsLocation() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let location = try await database.createLocation(.init(name: "Shelf 2"))
        let album = try await database.createAlbum(.init(title: "Album", hasCD: true, physicalLocationID: location.id))
        let box = try await database.createBoxSet(.init(title: "Collection", physicalLocationID: location.id))
        try await database.addAlbum(album.id, to: box.id, at: 1)
        let updated = try await database.album(id: album.id)
        #expect(updated?.hasCD == true)
        #expect(updated?.physicalLocationID == nil)
        #expect(try await database.currentRevision() == 4)
    }

    @Test("Locations can be listed and renamed")
    func locationManagement() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let location = try await database.createLocation(.init(name: "Shelf 2"))
        try await database.renameLocation(location.id, to: "Shelf 3")
        let locations = try await database.locations()
        #expect(locations.map(\.name) == ["Shelf 3"])
        #expect(try await database.currentRevision() == 2)
    }

    @Test("Location hierarchy supports safe moves and guarded deletion")
    func locationHierarchyManagement() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let parent = try await database.createLocation(.init(name: "Cabinet"))
        let child = try await database.createLocation(.init(name: "Shelf", parentID: parent.id))

        try await database.moveLocation(child.id, under: nil)
        #expect(try await database.locations().first(where: { $0.id == child.id })?.parentID == nil)

        let nested = try await database.createLocation(.init(name: "Drawer", parentID: parent.id))
        await #expect(throws: DatabaseError.invalidOperation("A location cannot be moved inside one of its descendants.")) {
            try await database.moveLocation(parent.id, under: nested.id)
        }
        await #expect(throws: DatabaseError.invalidOperation("Move or remove child locations before deleting this location.")) {
            try await database.deleteLocation(parent.id)
        }

        try await database.moveLocation(nested.id, under: nil)
        let album = try await database.createAlbum(.init(title: "Stored album", hasCD: true, physicalLocationID: parent.id))
        #expect(try await database.albums(matching: "Cabinet").contains(where: { $0.id == album.id }))
        await #expect(throws: DatabaseError.invalidOperation("Move albums using this location before deleting it.")) {
            try await database.deleteLocation(parent.id)
        }
        let unused = try await database.createLocation(.init(name: "Unused"))
        try await database.deleteLocation(unused.id)
        #expect(try await database.locations().contains(where: { $0.id == unused.id }) == false)
    }

    @Test("Manual lyrics retain language, type, and source")
    func manualLyricsPersistence() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Lyrics test"))
        let disc = try await database.createDisc(albumID: album.id, title: nil)
        let track = try await database.createTrack(discID: disc.id, draft: .init(title: "Song"))
        let entry = LyricsEntry(trackID: track.id, language: "zh-Hant", kind: .plain, text: "First line", source: "manual")
        try await database.saveLyrics(entry)
        #expect(try await database.lyrics(trackID: track.id) == [entry])
        try await database.deleteLyrics(entry.id)
        #expect(try await database.lyrics(trackID: track.id).isEmpty)
    }

    @Test("An invalid box set leaves album creation atomic")
    func invalidBoxSetRollsBackAlbum() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        await #expect(throws: DatabaseError.notFound("Box set")) {
            _ = try await database.createAlbum(.init(title: "Album", hasCD: true), in: BoxSetID())
        }
        #expect(try await database.albums().isEmpty)
        #expect(try await database.currentRevision() == 0)
    }

    @Test("Editing an album preserves identity and increments revision once")
    func albumEditing() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Original", editionLabel: "1980 pressing"))
        var draft = album.draft
        draft.title = "Corrected"
        draft.editionLabel = "Japan version"
        let updated = try await database.updateAlbum(album.id, with: draft)
        #expect(updated.id == album.id)
        #expect(updated.displayTitle == "Corrected — Japan version")
        #expect(try await database.currentRevision() == 2)
        let activity = try await database.recentCatalogueActivity(limit: 20)
        #expect(activity.contains { $0.entityType == "album" && $0.fieldName == "title" && $0.oldValue == "Original" && $0.newValue == "Corrected" && $0.revision == 2 })
        #expect(activity.contains { $0.entityType == "album" && $0.fieldName == "edition_label" && $0.oldValue == "1980 pressing" && $0.newValue == "Japan version" && $0.revision == 2 })
    }

    @Test("Catalogue search finds albums through aliases, tracks, contributors, boxes, and locations")
    func broadCatalogueSearch() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let location = try await database.createLocation(.init(name: "Listening Room"))
        let box = try await database.createBoxSet(.init(title: "Blue Note Box", physicalLocationID: location.id))
        let album = try await database.createAlbum(.init(title: "Opaque", catalogueNumber: "CAT-1"), in: box.id)
        _ = try await database.addAlbumAlias(albumID: album.id, name: "別名", kind: .original)
        let disc = try await database.createDisc(albumID: album.id)
        let track = try await database.createTrack(discID: disc.id, draft: .init(title: "Hidden Track"))
        let artist = try await database.createContributor(.init(name: "Searchable Artist"))
        try await database.addTrackContributor(artist.id, to: track.id, role: .performer)
        for query in ["別名", "Hidden Track", "Searchable Artist", "Blue Note", "Listening Room", "CAT-1"] {
            #expect(try await database.albums(matching: query).map(\.id) == [album.id])
        }
    }

    @Test("External metadata selection is persisted and applies only selected proposal fields")
    func externalMetadataSelection() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let root = try await database.createStorageRoot(.init(displayName: "Music", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let batch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "Music")
        try await database.recordImportCandidate(batchID: batch.id, payload: .init(relativePath: "album/01.flac", fileName: "01.flac", contentTypeIdentifier: "public.audio", fileSize: 1, modifiedAt: nil))
        let candidate = try #require(await database.importCandidates(batchID: batch.id).first)
        try await database.saveEmbeddedMetadata(.init(title: "Track", albumTitle: "Local title", artist: "Local artist", albumArtist: "Local artist", discNumber: 1, trackNumber: 1, durationMilliseconds: nil, rawTags: [:]), for: candidate.id)
        try await database.rebuildImportReleaseProposals(batchID: batch.id, drafts: [.init(title: "Local title", artist: "Local artist", discCount: 1, confidence: 1, candidateIDs: [candidate.id])])
        let proposal = try #require(await database.importReleaseProposals(batchID: batch.id).first)
        try await database.saveExternalMetadataSelection(importProposalID: proposal.id, provider: "musicbrainz", externalID: "mb-1", title: "Corrected title", artist: "Corrected artist", discCount: 2, releaseDate: "2022-09-28", trackTitles: ["Corrected track"])
        let selected = try #require(await database.externalMetadataSelection(importProposalID: proposal.id))
        #expect(selected.releaseDate == "2022-09-28")
        #expect(selected.trackTitles == ["Corrected track"])
        try await database.applyExternalMetadataSelection(selected, fields: .init(title: true, artist: false, discCount: true, releaseDate: true, trackTitles: true))
        let updated = try #require(await database.importReleaseProposals(batchID: batch.id).first)
        #expect(updated.title == "Corrected title")
        #expect(updated.artist == "Local artist")
        #expect(updated.discCount == 2)
        let updatedCandidate = try #require(await database.importCandidates(batchID: batch.id).first)
        #expect(updatedCandidate.metadata?.title == "Corrected track")
        #expect(updatedCandidate.metadata?.releaseYear == 2022)
        #expect(try await database.currentRevision() == 1)
    }

    @Test("Track and contributor corrections preserve identity and update catalogue data only")
    func trackAndContributorEditing() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Original album"))
        let disc = try await database.createDisc(albumID: album.id)
        let track = try await database.createTrack(discID: disc.id, draft: .init(title: "日本語の曲名"))
        let contributor = try await database.createContributor(.init(name: "日本語の歌手"))
        try await database.addTrackContributor(contributor.id, to: track.id, role: .performer)

        let correctedTrack = try await database.updateTrack(track.id, with: .init(title: "Corrected title", rating: 5))
        let correctedContributor = try await database.updateContributor(contributor.id, with: .init(name: "Corrected artist", sortName: "Artist, Corrected"))

        #expect(correctedTrack.id == track.id)
        #expect(try await database.tracks(discID: disc.id).first?.title == "Corrected title")
        #expect(try await database.tracks(discID: disc.id).first?.rating == 5)
        #expect(correctedContributor.id == contributor.id)
        #expect(try await database.trackContributors(trackID: track.id).first?.contributor.name == "Corrected artist")
        #expect(try await database.currentRevision() == 7)
        let activity = try await database.recentCatalogueActivity(limit: 30)
        #expect(activity.contains { $0.entityType == "track" && $0.entityID == track.id.description && $0.fieldName == "title" && $0.oldValue == "日本語の曲名" && $0.newValue == "Corrected title" && $0.revision == 6 })
        #expect(activity.contains { $0.entityType == "track" && $0.fieldName == "rating" && $0.oldValue == nil && $0.newValue == "5" && $0.revision == 6 })
    }

    @Test("Contributor credits can be removed without deleting their catalogue person")
    func contributorCreditRemoval() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Credits"))
        let disc = try await database.createDisc(albumID: album.id)
        let track = try await database.createTrack(discID: disc.id, draft: .init(title: "Track"))
        let contributor = try await database.createContributor(.init(name: "Guest"))
        try await database.addAlbumContributor(contributor.id, to: album.id, role: .albumArtist)
        try await database.addTrackContributor(contributor.id, to: track.id, role: .performer)

        let albumCredit = try #require(await database.albumContributors(albumID: album.id).first)
        let trackCredit = try #require(await database.trackContributors(trackID: track.id).first)
        try await database.updateAlbumContributorCredit(albumCredit.contributor.id, in: album.id, role: albumCredit.role, position: albumCredit.position, creditedName: "Guest Album")
        try await database.updateTrackContributorCredit(trackCredit.contributor.id, in: track.id, role: trackCredit.role, position: trackCredit.position, creditedName: "Guest Track", newRole: .composer)
        #expect(try await database.albumContributors(albumID: album.id).first?.creditedName == "Guest Album")
        let updatedTrackCredit = try #require(await database.trackContributors(trackID: track.id).first)
        #expect(updatedTrackCredit.creditedName == "Guest Track")
        #expect(updatedTrackCredit.role == .composer)
        try await database.deleteAlbumContributor(albumCredit.contributor.id, from: album.id, role: albumCredit.role, position: albumCredit.position)
        try await database.deleteTrackContributor(updatedTrackCredit.contributor.id, from: track.id, role: updatedTrackCredit.role, position: updatedTrackCredit.position)

        #expect(try await database.albumContributors(albumID: album.id).isEmpty)
        #expect(try await database.trackContributors(trackID: track.id).isEmpty)
        #expect(try await database.updateContributor(contributor.id, with: .init(name: "Guest Artist")).name == "Guest Artist")
    }

    @Test("Moving, reordering, and removing box members preserves placement rules")
    func boxMembershipManagement() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let shelf = try await database.createLocation(.init(name: "Shelf"))
        let box = try await database.createBoxSet(.init(title: "Collection", physicalLocationID: shelf.id))
        let first = try await database.createAlbum(.init(title: "First", hasCD: true), in: box.id)
        let second = try await database.createAlbum(.init(title: "Second", hasCD: true))
        try await database.moveAlbum(second.id, to: box.id)
        #expect(try await database.boxMembers(of: box.id).map(\.album.id) == [first.id, second.id])
        try await database.reorderAlbum(second.id, in: box.id, to: 1)
        #expect(try await database.boxMembers(of: box.id).map(\.album.id) == [second.id, first.id])
        try await database.removeAlbum(second.id, from: box.id, assigning: nil, locationUnknown: true)
        let removed = try #require(await database.album(id: second.id))
        #expect(removed.hasCD)
        #expect(removed.physicalLocationID == nil)
        #expect(removed.isPhysicalLocationUnknown)
        #expect(try await database.boxMembers(of: box.id).map(\.album.id) == [first.id])
    }

    @Test("Removing a box member without a location rolls back")
    func invalidBoxRemovalRollsBack() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let shelf = try await database.createLocation(.init(name: "Shelf"))
        let box = try await database.createBoxSet(.init(title: "Collection", physicalLocationID: shelf.id))
        let album = try await database.createAlbum(.init(title: "Album", hasCD: true), in: box.id)
        await #expect(throws: DatabaseError.invalidOperation("Choose a physical location or explicitly mark the location unknown before removing an album from its box.")) {
            try await database.removeAlbum(album.id, from: box.id, assigning: nil, locationUnknown: false)
        }
        #expect(try await database.boxMembers(of: box.id).map(\.album.id) == [album.id])
    }

    @Test("Only empty box sets can be soft-deleted and restored")
    func emptyBoxSetRecovery() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let location = try await database.createLocation(.init(name: "Shelf"))
        let empty = try await database.createBoxSet(.init(title: "Empty", physicalLocationID: location.id))
        try await database.softDeleteEmptyBoxSet(empty.id)
        #expect(try await database.boxSets().isEmpty)
        #expect(try await database.deletedBoxSets().map(\.id) == [empty.id])
        try await database.restoreBoxSet(empty.id)
        #expect(try await database.boxSets().map(\.id) == [empty.id])
    }

    @Test("Discs, tracks, aliases, and contributor roles preserve catalogue order")
    func catalogueContent() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Album"))
        let firstDisc = try await database.createDisc(albumID: album.id, title: "Disc One")
        let secondDisc = try await database.createDisc(albumID: album.id, title: "Disc Two")
        #expect(try await database.discs(albumID: album.id).map(\.id) == [firstDisc.id, secondDisc.id])
        let firstTrack = try await database.createTrack(discID: firstDisc.id, draft: .init(title: "First"))
        let secondTrack = try await database.createTrack(discID: firstDisc.id, draft: .init(title: "Second", durationMilliseconds: 210_000))
        #expect(try await database.tracks(discID: firstDisc.id).map(\.id) == [firstTrack.id, secondTrack.id])
        let alias = try await database.addAlbumAlias(albumID: album.id, name: "別名", kind: .original, locale: "ja")
        #expect(alias.name == "別名")
        let contributor = try await database.createContributor(.init(name: "Miles Davis"))
        try await database.addAlbumContributor(contributor.id, to: album.id, role: .albumArtist)
        #expect(try await database.albumContributors(albumID: album.id).first?.contributor.name == "Miles Davis")
        #expect(try await database.contributors().map(\.id) == [contributor.id])
        #expect(try await database.albums(creditedTo: contributor.id).map(\.id) == [album.id])
    }

    @Test("Discs can be reordered and deleted while preserving remaining order")
    func discManagement() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Multi-disc"))
        let first = try await database.createDisc(albumID: album.id, title: "One")
        let second = try await database.createDisc(albumID: album.id, title: "Two")
        let third = try await database.createDisc(albumID: album.id, title: "Three")

        try await database.reorderDisc(third.id, in: album.id, to: 1)
        #expect(try await database.discs(albumID: album.id).map(\.id) == [third.id, first.id, second.id])
        try await database.deleteDisc(first.id)
        let remaining = try await database.discs(albumID: album.id)
        #expect(remaining.map(\.id) == [third.id, second.id])
        #expect(remaining.map(\.number) == [1, 2])
    }

    @Test("Track credits, artwork selection, and content removal are persisted safely")
    func detailedCatalogueContent() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Album"))
        let disc = try await database.createDisc(albumID: album.id, title: nil)
        let first = try await database.createTrack(discID: disc.id, draft: .init(title: "First"))
        let second = try await database.createTrack(discID: disc.id, draft: .init(title: "Second"))
        let contributor = try await database.createContributor(.init(name: "Guest"))
        try await database.addTrackContributor(contributor.id, to: first.id, role: .performer, creditedName: "G. Artist")
        #expect(try await database.trackContributors(trackID: first.id).first?.creditedName == "G. Artist")
        _ = try await database.addAlbumArtwork(albumID: album.id, localPath: "/art/first.jpg")
        let selected = try await database.addAlbumArtwork(albumID: album.id, localPath: "/art/second.jpg")
        #expect(try await database.albumArtwork(albumID: album.id).filter(\.isSelected).map(\.id) == [selected.id])
        #expect(try await database.selectedFrontArtworkPaths() == [album.id: "/art/second.jpg"])
        try await database.deleteTrack(first.id)
        #expect(try await database.tracks(discID: disc.id).map(\.number) == [1])
        #expect(try await database.tracks(discID: disc.id).first?.id == second.id)
        let alias = try await database.addAlbumAlias(albumID: album.id, name: "Alternate", kind: .alternate)
        try await database.deleteAlbumAlias(alias.id)
        #expect(try await database.albumAliases(albumID: album.id).isEmpty)
        let activity = try await database.recentCatalogueActivity(limit: 100)
        #expect(activity.contains { $0.entityType == "album_alias" && $0.entityID == alias.id.uuidString.lowercased() && $0.fieldName == "name" && $0.newValue == "Alternate" })
        #expect(activity.contains { $0.entityType == "album_alias" && $0.entityID == alias.id.uuidString.lowercased() && $0.fieldName == "kind" && $0.newValue == AlbumAliasKind.alternate.rawValue })
        #expect(activity.contains { $0.entityType == "album_alias" && $0.entityID == alias.id.uuidString.lowercased() && $0.fieldName == "name" && $0.oldValue == "Alternate" && $0.newValue == nil })
    }

    @Test("Legacy album artwork can be migrated without changing its selection")
    func migratesLegacyArtwork() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Artwork migration"))
        let legacy = try await database.addAlbumArtwork(albumID: album.id, localPath: "/legacy/cover.jpg", source: "folder-artwork")

        let migrated = try await database.migrateAlbumArtwork(legacy.id, to: "/managed/cover.jpg")

        #expect(migrated.id == legacy.id)
        #expect(migrated.localPath == "/managed/cover.jpg")
        #expect(migrated.source == "managed-migrated")
        #expect(migrated.isSelected)
        let loaded = try #require(await database.albumArtwork(albumID: album.id).first(where: { $0.id == legacy.id }))
        #expect(loaded.localPath == "/managed/cover.jpg")
        #expect(loaded.source == "managed-migrated")
        #expect(try await database.currentRevision() == 3)
        let activity = try await database.recentCatalogueActivity(limit: 30)
        #expect(activity.contains { $0.entityType == "artwork" && $0.entityID == legacy.id.uuidString.lowercased() && $0.fieldName == "local_path" && $0.oldValue == "/legacy/cover.jpg" && $0.newValue == "/managed/cover.jpg" && $0.revision == 3 })
        #expect(activity.contains { $0.entityType == "artwork" && $0.fieldName == "source" && $0.oldValue == "folder-artwork" && $0.newValue == "managed-migrated" && $0.revision == 3 })
    }

    @Test("Storage roots preserve bookmarks and offline state without deletion")
    func storageRoots() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let bookmark = Data([0x01, 0x02, 0x03])
        let root = try await database.createStorageRoot(.init(displayName: "NAS Music", lastKnownPath: "/Volumes/Music", bookmarkData: bookmark))
        #expect(try await database.storageRoots().first?.bookmarkData == bookmark)
        #expect(try await database.storageRoots().first?.scope == .localOnly)
        try await database.updateStorageRootScope(root.id, to: .nasPublished)
        #expect(try await database.storageRoots().first?.scope == .nasPublished)
        try await database.updateStorageRootAccess(root.id, status: .offline)
        let offline = try #require(await database.storageRoots().first)
        #expect(offline.status == .offline)
        #expect(offline.lastKnownPath == "/Volumes/Music")
        #expect(offline.bookmarkData == bookmark)
        try await database.renameStorageRoot(root.id, to: "NAS")
        #expect(try await database.storageRoots().first?.displayName == "NAS")
        try await database.deleteStorageRoot(root.id)
        #expect(try await database.storageRoots().isEmpty)
        #expect(try await database.currentRevision() == 5)
    }

    @Test("Companion publication lists only shared root names and IDs while preserving the v1 schema")
    func publishesPlaybackRootLabels() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "PlaybackRootExport-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appending(path: "Catalogue.sqlite")
        let database = try MusicDatabase(url: url)
        try await database.migrate()
        let shared = try await database.createStorageRoot(.init(
            displayName: "Shared Music", lastKnownPath: "/Volumes/PrivateMount", bookmarkData: Data([1, 2, 3]),
            volumeIdentifier: "private-volume", status: .offline, scope: .nasPublished
        ))
        let pathLabel = try await database.createStorageRoot(.init(
            displayName: "/Users/Private/Shared", lastKnownPath: "/Volumes/AnotherMount", bookmarkData: nil,
            scope: .nasPublished
        ))
        let local = try await database.createStorageRoot(.init(
            displayName: "Private Music", lastKnownPath: "/Users/Private/Music", bookmarkData: nil
        ))

        let (_, json) = try await database.publicationRevisionAndJSON()
        let document = try #require(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        #expect(document["schemaVersion"] as? Int == 10)
        let roots = try #require(document["playbackRoots"] as? [[String: String]])
        #expect(roots == [
            ["id": pathLabel.id.description],
            ["id": shared.id.description, "displayName": "Shared Music"]
        ])
        #expect(!json.contains(local.id.description))
        #expect(!json.contains("/Volumes/"))
        #expect(!json.contains("/Users/"))
        #expect(!json.contains("private-volume"))

        try await database.renameStorageRoot(shared.id, to: "Shared Recordings")
        let (_, renamed) = try await database.publicationRevisionAndJSON()
        #expect(renamed.contains("Shared Recordings"))
        #expect(renamed.contains(shared.id.description))
        let fullExport = try await database.catalogueExportJSON()
        #expect(!fullExport.contains("playbackRoots"))
    }

    @Test("The companion snapshot publishes only ordered album artist display credits for shared albums")
    func publishesAlbumArtistCredits() async throws {
        let directory = FileManager.default.temporaryDirectory.appending(path: "SnapshotArtists-\(UUID())")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let database = try MusicDatabase(url: directory.appending(path: "Catalogue.sqlite"))
        try await database.migrate()
        let root = try await database.createStorageRoot(.init(
            displayName: "Shared Records", lastKnownPath: "/Volumes/ExampleShare", bookmarkData: nil, scope: .nasPublished
        ))
        let batch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "Synthetic track")
        try await database.recordImportCandidate(batchID: batch.id, payload: .init(
            relativePath: "Record/Track.flac", fileName: "Track.flac", contentTypeIdentifier: "org.xiph.flac",
            fileSize: 1, modifiedAt: nil
        ))
        let candidate = try #require(await database.importCandidates(batchID: batch.id).first)
        try await database.saveEmbeddedMetadata(
            .init(title: "Synthetic Track", albumTitle: "Shared Record", artist: nil, albumArtist: nil,
                  discNumber: 1, trackNumber: 1, durationMilliseconds: 1000, rawTags: [:]),
            for: candidate.id
        )
        try await database.rebuildImportReleaseProposals(batchID: batch.id, drafts: [
            .init(title: "Shared Record", artist: nil, discCount: 1, confidence: 1, candidateIDs: [candidate.id])
        ])
        let proposal = try #require(await database.importReleaseProposals(batchID: batch.id).first)
        let publishedAlbum = try await database.confirmImportReleaseProposal(proposal.id)
        let (_, withoutArtist) = try await database.publicationRevisionAndJSON()
        #expect(!withoutArtist.contains("albumArtist"))

        let credited = try await database.createContributor(.init(name: "Canonical Artist"))
        let guest = try await database.createContributor(.init(name: "Second Artist"))
        let composer = try await database.createContributor(.init(name: "Private Composer"))
        try await database.addAlbumContributor(credited.id, to: publishedAlbum, role: .albumArtist, creditedName: "Zed Quartet")
        try await database.addAlbumContributor(guest.id, to: publishedAlbum, role: .albumArtist)
        try await database.addAlbumContributor(composer.id, to: publishedAlbum, role: .composer)
        _ = try await database.createAlbum(.init(title: "Unshared Record"), in: nil, contributors: [
            .init(name: "Unshared Artist", role: .albumArtist)
        ])
        _ = try await database.addAlbumArtwork(albumID: publishedAlbum, localPath: "/Users/Example/ManagedArtwork/cover.jpg")

        let (_, json) = try await database.publicationRevisionAndJSON()
        let snapshot = try #require(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        let albums = try #require(snapshot["albums"] as? [[String: Any]])
        let artist = try #require(albums.first?["albumArtist"] as? String)
        #expect(albums.count == 1)
        #expect(snapshot["schemaVersion"] as? Int == 10)
        #expect(artist == "Zed Quartet, Second Artist")
        #expect(try await database.albumBrowseSummaries()[publishedAlbum]?.artist == artist)
        for privateValue in ["Canonical Artist", "Private Composer", "Unshared Artist", "/Users/Example/", "cover.jpg"] {
            #expect(!json.contains(privateValue))
        }
        let fullExport = try await database.catalogueExportJSON()
        #expect(!fullExport.contains("albumArtist"))
    }

    @Test("Import Inbox persists scan candidates without changing the catalogue")
    func importInboxPersistence() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let root = try await database.createStorageRoot(.init(displayName: "Music", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let batch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        let payload = ImportCandidatePayload(relativePath: "Artist/Album/song.mp3", fileName: "song.mp3", contentTypeIdentifier: "public.mp3", fileSize: 123, modifiedAt: nil)
        try await database.recordImportCandidate(batchID: batch.id, payload: payload)
        try await database.recordImportError(batchID: batch.id, message: "Unreadable item")
        try await database.finishImportBatch(batch.id, status: .completed)
        let loaded = try #require(await database.importBatches().first)
        #expect(loaded.status == .completed)
        #expect(loaded.processedCount == 2)
        #expect(loaded.candidateCount == 1)
        #expect(loaded.errorCount == 1)
        #expect(try await database.importCandidates(batchID: batch.id).first?.payload == payload)
        #expect(try await database.albums().isEmpty)
        #expect(try await database.currentRevision() == 1)
    }

    @Test("Metadata proposals persist approval without creating catalogue records")
    func metadataProposalReview() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let root = try await database.createStorageRoot(.init(displayName: "Music", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let batch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        try await database.recordImportCandidate(batchID: batch.id, payload: .init(relativePath: "Album/song.mp3", fileName: "song.mp3", contentTypeIdentifier: "public.mp3", fileSize: 123, modifiedAt: nil))
        let candidate = try #require(await database.importCandidates(batchID: batch.id).first)
        try await database.saveEmbeddedMetadata(.init(title: "Song", albumTitle: "Album", artist: "Artist", albumArtist: nil, discNumber: 1, trackNumber: 1, durationMilliseconds: 1000, rawTags: ["album": "Album"]), for: candidate.id)
        try await database.rebuildImportReleaseProposals(batchID: batch.id, drafts: [.init(title: "Album", artist: "Artist", discCount: 1, confidence: 0.9, candidateIDs: [candidate.id])])
        let proposal = try #require(await database.importReleaseProposals(batchID: batch.id).first)
        #expect(proposal.status == .proposed)
        try await database.updateImportReleaseProposal(proposal.id, status: .approved)
        #expect(try await database.importReleaseProposals(batchID: batch.id).first?.status == .approved)
        #expect(try await database.albums().isEmpty)
        #expect(try await database.currentRevision() == 1)
    }

    @Test("Proposed release creates its catalogue edition in one transaction")
    func proposedReleaseCreatesEdition() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let root = try await database.createStorageRoot(.init(displayName: "Music", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let batch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        try await database.recordImportCandidate(batchID: batch.id, payload: .init(relativePath: "Album/song.flac", fileName: "song.flac", contentTypeIdentifier: "org.xiph.flac", fileSize: 123, modifiedAt: nil))
        let candidate = try #require(await database.importCandidates(batchID: batch.id).first)
        try await database.saveEmbeddedMetadata(.init(title: "Song", albumTitle: "Album", artist: "Artist", albumArtist: nil, discNumber: 1, trackNumber: 1, durationMilliseconds: 1000, rawTags: [:]), for: candidate.id)
        try await database.rebuildImportReleaseProposals(batchID: batch.id, drafts: [.init(title: "Album", artist: "Artist", discCount: 1, confidence: 0.9, candidateIDs: [candidate.id])])
        let proposal = try #require(await database.importReleaseProposals(batchID: batch.id).first)
        #expect(proposal.status == .proposed)

        let albumID = try await database.confirmImportReleaseProposal(proposal.id)

        let confirmed = try #require(await database.importReleaseProposals(batchID: batch.id).first)
        #expect(confirmed.status == .approved)
        #expect(confirmed.createdAlbumID == albumID)
        #expect(try await database.albums().map(\.id) == [albumID])
    }

    @Test("Approved proposal confirmation is idempotent and derives offline health")
    func confirmedDigitalAssets() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let root = try await database.createStorageRoot(.init(displayName: "Music", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let batch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        try await database.recordImportCandidate(batchID: batch.id, payload: .init(relativePath: "Album/song.mp3", fileName: "song.mp3", contentTypeIdentifier: "public.mp3", fileSize: 123, modifiedAt: nil))
        let candidate = try #require(await database.importCandidates(batchID: batch.id).first)
        try await database.saveEmbeddedMetadata(.init(title: "Song", albumTitle: "Album", artist: "Artist", albumArtist: nil, discNumber: 1, trackNumber: 1, durationMilliseconds: 1000, rawTags: ["TITLE": "Song"], provenance: "test", releaseYear: 2001, genre: "Classical", codec: "FLAC", sampleRateHz: 44_100, bitDepth: 16, channelCount: 2), for: candidate.id)
        try await database.rebuildImportReleaseProposals(batchID: batch.id, drafts: [.init(title: "Album", artist: "Artist", discCount: 1, confidence: 0.9, candidateIDs: [candidate.id])])
        let proposal = try #require(await database.importReleaseProposals(batchID: batch.id).first)
        try await database.updateImportReleaseProposal(proposal.id, status: .approved)
        try await database.updateStorageRootAccess(root.id, status: .offline)
        let firstAlbumID = try await database.confirmImportReleaseProposal(proposal.id)
        let secondAlbumID = try await database.confirmImportReleaseProposal(proposal.id)
        #expect(firstAlbumID == secondAlbumID)
        #expect(try await database.albums().map(\.id) == [firstAlbumID])
        #expect(try await database.libraryHealthIssues().map(\.kind) == [.offline, .missingArtwork])
        let offlineSummary = try #require(await database.albumBrowseSummaries()[firstAlbumID])
        #expect(offlineSummary.artist == "Artist")
        #expect(offlineSummary.hasDigitalAssets)
        #expect(offlineSummary.storageRootIDs == [root.id])
        #expect(offlineSummary.availability.status == .offline)
        #expect(!offlineSummary.canPlay)
        try await database.updateStorageRootAccess(root.id, status: .available)
        // Reconnecting a root alone must not invent a verified usable asset.
        let importedAsset = try #require(await database.digitalAssetIDs(albumID: firstAlbumID).first)
        try await database.updateAssetAvailability(importedAsset, to: .available)
        let availableSummary = try #require(await database.albumBrowseSummaries()[firstAlbumID])
        #expect(availableSummary.availability.status == .complete)
        #expect(availableSummary.canPlay)
        let extraDisc = try await database.createDisc(albumID: firstAlbumID)
        _ = try await database.createTrack(discID: extraDisc.id, draft: .init(title: "Unattached"))
        #expect(try await database.albumBrowseSummaries()[firstAlbumID]?.availability.status == .partial)
        try await database.updateStorageRootAccess(root.id, status: .permissionRequired)
        #expect(try await database.albumBrowseSummaries()[firstAlbumID]?.availability.status == .broken)
        let disc = try #require(await database.discs(albumID: firstAlbumID).first)
        let track = try #require(await database.tracks(discID: disc.id).first)
        let metadata = try #require(await database.embeddedMetadata(trackID: track.id))
        #expect(metadata.rawTags["TITLE"] == "Song")
        #expect(metadata.codec == "FLAC")
        let playlist = try await database.createPlaylist(name: "Temporary")
        try await database.addTrack(track.id, to: playlist.id)
        try await database.deleteTrack(track.id)
        #expect(try await database.tracks(discID: disc.id).isEmpty)
        #expect(try await database.digitalAssetIDs(albumID: firstAlbumID).isEmpty)
        #expect(try await database.playlistItems(playlistID: playlist.id).isEmpty)
    }

    @Test("Completed available rescans require confirmation before marking an asset missing")
    func rescanMissingAssetReview() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let root = try await database.createStorageRoot(.init(displayName: "Music", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let initialBatch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        try await database.recordImportCandidate(batchID: initialBatch.id, payload: .init(relativePath: "Album/song.flac", fileName: "song.flac", contentTypeIdentifier: "public.audio", fileSize: 1, modifiedAt: nil))
        let candidate = try #require(await database.importCandidates(batchID: initialBatch.id).first)
        try await database.saveEmbeddedMetadata(.init(title: "Song", albumTitle: "Album", artist: "Artist", albumArtist: nil, discNumber: 1, trackNumber: 1, durationMilliseconds: 1000, rawTags: [:]), for: candidate.id)
        try await database.rebuildImportReleaseProposals(batchID: initialBatch.id, drafts: [.init(title: "Album", artist: "Artist", discCount: 1, confidence: 1, candidateIDs: [candidate.id])])
        let proposal = try #require(await database.importReleaseProposals(batchID: initialBatch.id).first)
        try await database.updateImportReleaseProposal(proposal.id, status: .approved)
        let albumID = try await database.confirmImportReleaseProposal(proposal.id)
        let assetID = try #require(await database.digitalAssetIDs(albumID: albumID).first)

        let rescan = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        try await database.finishImportBatch(rescan.id, status: .completed)
        try await database.reconcileCompletedScan(batchID: rescan.id, rootID: root.id, discoveredRelativePaths: [])
        let review = try #require(await database.missingAssetReviews(batchID: rescan.id).first)
        #expect(review.id == assetID)
        #expect(try await database.digitalAssetIDs(albumID: albumID) == [assetID])

        try await database.confirmAssetMissing(assetID, in: rescan.id)
        #expect(try await database.missingAssetReviews(batchID: rescan.id).isEmpty)
        #expect(try await database.digitalAssetIDs(albumID: albumID) == [assetID])
        let disc = try #require(await database.discs(albumID: albumID).first)
        let track = try #require(await database.tracks(discID: disc.id).first)
        #expect(try await database.playbackAsset(trackID: track.id)?.availability == .missing)
    }

    @Test("Rescans distinguish unregistered audio files from existing asset paths")
    func rescanNewAudioCandidates() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let root = try await database.createStorageRoot(.init(displayName: "Music", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let initial = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        try await database.recordImportCandidate(batchID: initial.id, payload: .init(relativePath: "Album/known.flac", fileName: "known.flac", contentTypeIdentifier: "public.audio", fileSize: 1, modifiedAt: nil))
        let initialCandidate = try #require(await database.importCandidates(batchID: initial.id).first)
        try await database.saveEmbeddedMetadata(.init(title: "Known", albumTitle: "Album", artist: "Artist", albumArtist: nil, discNumber: 1, trackNumber: 1, durationMilliseconds: 1000, rawTags: [:]), for: initialCandidate.id)
        try await database.rebuildImportReleaseProposals(batchID: initial.id, drafts: [.init(title: "Album", artist: "Artist", discCount: 1, confidence: 1, candidateIDs: [initialCandidate.id])])
        let proposal = try #require(await database.importReleaseProposals(batchID: initial.id).first)
        try await database.updateImportReleaseProposal(proposal.id, status: .approved)
        _ = try await database.confirmImportReleaseProposal(proposal.id)

        let rescan = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        try await database.recordImportCandidate(batchID: rescan.id, payload: .init(relativePath: "Album/known.flac", fileName: "known.flac", contentTypeIdentifier: "public.audio", fileSize: 1, modifiedAt: nil))
        try await database.recordImportCandidate(batchID: rescan.id, payload: .init(relativePath: "Album/new.flac", fileName: "new.flac", contentTypeIdentifier: "public.audio", fileSize: 1, modifiedAt: nil))
        #expect(try await database.unregisteredImportCandidates(batchID: rescan.id).compactMap(\.payload?.relativePath) == ["Album/new.flac"])
    }

    @Test("A reviewed missing asset reference can be removed without deleting its track")
    func removesReviewedMissingAssetReference() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let root = try await database.createStorageRoot(.init(displayName: "Music", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let initialBatch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        try await database.recordImportCandidate(batchID: initialBatch.id, payload: .init(relativePath: "Album/song.flac", fileName: "song.flac", contentTypeIdentifier: "public.audio", fileSize: 1, modifiedAt: nil))
        let candidate = try #require(await database.importCandidates(batchID: initialBatch.id).first)
        try await database.saveEmbeddedMetadata(.init(title: "Song", albumTitle: "Album", artist: "Artist", albumArtist: nil, discNumber: 1, trackNumber: 1, durationMilliseconds: 1000, rawTags: [:]), for: candidate.id)
        try await database.rebuildImportReleaseProposals(batchID: initialBatch.id, drafts: [.init(title: "Album", artist: "Artist", discCount: 1, confidence: 1, candidateIDs: [candidate.id])])
        let proposal = try #require(await database.importReleaseProposals(batchID: initialBatch.id).first)
        try await database.updateImportReleaseProposal(proposal.id, status: .approved)
        let albumID = try await database.confirmImportReleaseProposal(proposal.id)
        let assetID = try #require(await database.digitalAssetIDs(albumID: albumID).first)
        let disc = try #require(await database.discs(albumID: albumID).first)
        let track = try #require(await database.tracks(discID: disc.id).first)

        let rescan = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        try await database.finishImportBatch(rescan.id, status: .completed)
        try await database.reconcileCompletedScan(batchID: rescan.id, rootID: root.id, discoveredRelativePaths: [])
        try await database.removeMissingAssetReference(assetID, in: rescan.id)

        #expect(try await database.missingAssetReviews(batchID: rescan.id).isEmpty)
        #expect(try await database.digitalAssetIDs(albumID: albumID).isEmpty)
        #expect(try await database.tracks(discID: disc.id).map(\.id) == [track.id])
    }

    @Test("Approved import assigns unique catalogue positions for duplicate embedded track numbers")
    func importedDuplicateTrackNumbersAreRecovered() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let root = try await database.createStorageRoot(.init(displayName: "Music", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let batch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        for path in ["Album/01.flac", "Album/02.flac", "Album/03.flac"] {
            try await database.recordImportCandidate(batchID: batch.id, payload: .init(relativePath: path, fileName: URL(fileURLWithPath: path).lastPathComponent, contentTypeIdentifier: "public.audio", fileSize: 1, modifiedAt: nil))
        }
        let candidates = try await database.importCandidates(batchID: batch.id)
        for (candidate, number) in zip(candidates, [1, 1, 0]) {
            try await database.saveEmbeddedMetadata(.init(title: candidate.payload?.fileName, albumTitle: "Duplicate tags", artist: "Artist", albumArtist: nil, discNumber: 1, trackNumber: number, durationMilliseconds: nil, rawTags: [:]), for: candidate.id)
        }
        try await database.rebuildImportReleaseProposals(batchID: batch.id, drafts: [.init(title: "Duplicate tags", artist: "Artist", discCount: 1, confidence: 1, candidateIDs: candidates.map(\.id))])
        let proposal = try #require(await database.importReleaseProposals(batchID: batch.id).first)
        try await database.updateImportReleaseProposal(proposal.id, status: .approved)

        let albumID = try await database.confirmImportReleaseProposal(proposal.id)

        let disc = try #require(await database.discs(albumID: albumID).first)
        #expect(try await database.tracks(discID: disc.id).map(\.number) == [1, 2, 3])
        #expect(try await database.albums().map(\.id) == [albumID])
    }

    @Test("Proposed import attaches digital files to an exactly matching catalogue edition in one transaction")
    func importAttachesToMatchingExistingAlbum() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let target = try await database.createAlbum(.init(title: "Catalogue title", editionLabel: "Japan pressing"))
        let disc = try await database.createDisc(albumID: target.id)
        let firstTrack = try await database.createTrack(discID: disc.id, draft: .init(title: "Catalogue first"))
        let secondTrack = try await database.createTrack(discID: disc.id, draft: .init(title: "Catalogue second"))
        let root = try await database.createStorageRoot(.init(displayName: "Music", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let batch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        for path in ["Rip/02.flac", "Rip/01.flac"] {
            try await database.recordImportCandidate(batchID: batch.id, payload: .init(relativePath: path, fileName: URL(fileURLWithPath: path).lastPathComponent, contentTypeIdentifier: "org.xiph.flac", fileSize: 10, modifiedAt: nil))
        }
        let candidates = try await database.importCandidates(batchID: batch.id)
        for candidate in candidates {
            let number = candidate.payload?.fileName == "01.flac" ? 1 : 2
            try await database.saveEmbeddedMetadata(.init(title: "Imported \(number)", albumTitle: "Different embedded title", artist: "Embedded artist", albumArtist: nil, discNumber: 1, trackNumber: number, durationMilliseconds: number * 1_000, rawTags: [:], codec: "FLAC"), for: candidate.id)
        }
        try await database.rebuildImportReleaseProposals(batchID: batch.id, drafts: [.init(title: "Different embedded title", artist: "Embedded artist", discCount: 1, confidence: 1, candidateIDs: candidates.map(\.id))])
        let proposal = try #require(await database.importReleaseProposals(batchID: batch.id).first)
        let preview = try await database.importAttachmentPreview(proposalID: proposal.id, albumID: target.id)
        #expect(preview.isCompatible)
        #expect(preview.mode == .attachToExistingTracks)
        #expect(preview.pairs.map(\.catalogueTrackID) == [firstTrack.id, secondTrack.id])
        #expect(preview.pairs.map(\.importedTrackNumber) == [1, 2])
        let revisionBefore = try await database.currentRevision()

        let attachedAlbumID = try await database.attachImportReleaseProposal(proposal.id, to: target.id)

        #expect(attachedAlbumID == target.id)
        #expect(try await database.currentRevision() == revisionBefore + 1)
        #expect(try await database.albums().map(\.displayTitle) == ["Catalogue title — Japan pressing"])
        #expect(try await database.tracks(discID: disc.id).map(\.title) == ["Catalogue first", "Catalogue second"])
        #expect(try await database.digitalAssetIDs(albumID: target.id).count == 2)
        #expect(try await database.createdAlbumID(forImportProposal: proposal.id) == target.id)
        #expect(try await database.importReleaseProposals(batchID: batch.id).first?.status == .approved)
        #expect(try await database.attachImportReleaseProposal(proposal.id, to: target.id) == target.id)
        #expect(try await database.currentRevision() == revisionBefore + 1)
    }

    @Test("Import attachment refuses a track-count mismatch without partial writes")
    func importAttachmentMismatchRollsBack() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let target = try await database.createAlbum(.init(title: "Existing edition"))
        let disc = try await database.createDisc(albumID: target.id)
        _ = try await database.createTrack(discID: disc.id, draft: .init(title: "Only catalogue track"))
        let root = try await database.createStorageRoot(.init(displayName: "Music", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let batch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        for number in 1...2 {
            let path = "Rip/\(number).flac"
            try await database.recordImportCandidate(batchID: batch.id, payload: .init(relativePath: path, fileName: "\(number).flac", contentTypeIdentifier: "org.xiph.flac", fileSize: 10, modifiedAt: nil))
        }
        let candidates = try await database.importCandidates(batchID: batch.id)
        for (number, candidate) in candidates.enumerated() {
            try await database.saveEmbeddedMetadata(.init(title: "Imported \(number + 1)", albumTitle: "Import", artist: nil, albumArtist: nil, discNumber: 1, trackNumber: number + 1, durationMilliseconds: nil, rawTags: [:]), for: candidate.id)
        }
        try await database.rebuildImportReleaseProposals(batchID: batch.id, drafts: [.init(title: "Import", artist: nil, discCount: 1, confidence: 1, candidateIDs: candidates.map(\.id))])
        let proposal = try #require(await database.importReleaseProposals(batchID: batch.id).first)
        try await database.updateImportReleaseProposal(proposal.id, status: .approved)
        let revisionBefore = try await database.currentRevision()

        let preview = try await database.importAttachmentPreview(proposalID: proposal.id, albumID: target.id)
        #expect(!preview.isCompatible)
        #expect(preview.compatibilityMessage.contains("2 imported files but 1 catalogue tracks"))
        do {
            _ = try await database.attachImportReleaseProposal(proposal.id, to: target.id)
            Issue.record("A mismatched import must not attach any assets.")
        } catch let error as DatabaseError {
            #expect(error.errorDescription?.contains("2 imported files but 1 catalogue tracks") == true)
        }
        #expect(try await database.digitalAssetIDs(albumID: target.id).isEmpty)
        #expect(try await database.createdAlbumID(forImportProposal: proposal.id) == nil)
        #expect(try await database.currentRevision() == revisionBefore)
    }

    @Test("Approved import can populate an empty existing catalogue album")
    func importPopulatesEmptyExistingAlbum() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let target = try await database.createAlbum(.init(title: "Manually catalogued edition", editionLabel: "Keep this label", discCount: 1, hasCD: true))
        let root = try await database.createStorageRoot(.init(displayName: "Music", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let batch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        for number in 1...2 {
            let path = "Rip/0\(number).flac"
            try await database.recordImportCandidate(batchID: batch.id, payload: .init(relativePath: path, fileName: "0\(number).flac", contentTypeIdentifier: "org.xiph.flac", fileSize: 10, modifiedAt: nil))
        }
        let candidates = try await database.importCandidates(batchID: batch.id)
        for (number, candidate) in candidates.enumerated() {
            try await database.saveEmbeddedMetadata(.init(title: "Imported title \(number + 1)", albumTitle: "Wrong embedded album", artist: "Wrong artist", albumArtist: nil, discNumber: 1, trackNumber: number + 1, durationMilliseconds: nil, rawTags: [:]), for: candidate.id)
        }
        try await database.rebuildImportReleaseProposals(batchID: batch.id, drafts: [.init(title: "Wrong embedded album", artist: "Wrong artist", discCount: 1, confidence: 1, candidateIDs: candidates.map(\.id))])
        let proposal = try #require(await database.importReleaseProposals(batchID: batch.id).first)
        try await database.updateImportReleaseProposal(proposal.id, status: .approved)

        let preview = try await database.importAttachmentPreview(proposalID: proposal.id, albumID: target.id)
        #expect(preview.isCompatible)
        #expect(preview.mode == .populateEmptyAlbum)
        #expect(preview.pairs.allSatisfy { $0.catalogueTrackID == nil })
        _ = try await database.attachImportReleaseProposal(proposal.id, to: target.id)

        #expect(try await database.albums().map(\.displayTitle) == ["Manually catalogued edition — Keep this label"])
        let disc = try #require(await database.discs(albumID: target.id).first)
        #expect(try await database.tracks(discID: disc.id).map(\.title) == ["Imported title 1", "Imported title 2"])
        #expect(try await database.digitalAssetIDs(albumID: target.id).count == 2)
    }

    @Test("Applying a relink proposal changes only the stored catalogue path")
    func applyRelinkProposal() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let root = try await database.createStorageRoot(.init(displayName: "Music", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let batch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        try await database.recordImportCandidate(batchID: batch.id, payload: .init(relativePath: "Album/old-song.mp3", fileName: "old-song.mp3", contentTypeIdentifier: "public.mp3", fileSize: 123, modifiedAt: nil))
        let candidate = try #require(await database.importCandidates(batchID: batch.id).first)
        try await database.saveEmbeddedMetadata(.init(title: "Song", albumTitle: "Album", artist: "Artist", albumArtist: nil, discNumber: 1, trackNumber: 1, durationMilliseconds: 1000, rawTags: [:]), for: candidate.id)
        try await database.rebuildImportReleaseProposals(batchID: batch.id, drafts: [.init(title: "Album", artist: "Artist", discCount: 1, confidence: 0.9, candidateIDs: [candidate.id])])
        let importProposal = try #require(await database.importReleaseProposals(batchID: batch.id).first)
        try await database.updateImportReleaseProposal(importProposal.id, status: .approved)
        let albumID = try await database.confirmImportReleaseProposal(importProposal.id)
        let assetID = try #require(await database.digitalAssetIDs(albumID: albumID).first)
        let revisionBeforeHealthCheck = try await database.currentRevision()
        try await database.updateAssetAvailability(assetID, to: .missing)
        #expect(try await database.libraryHealthIssues().map(\.kind).contains(.missing))
        try await database.updateAssetAvailability(assetID, to: .available)
        #expect(try await database.libraryHealthIssues().map(\.kind) == [.missingArtwork])
        #expect(try await database.currentRevision() == revisionBeforeHealthCheck)
        let relink = try await database.proposeRelink(assetID: assetID, proposedRelativePath: "Album/new-song.mp3")
        let duplicateRelink = try await database.proposeRelink(assetID: assetID, proposedRelativePath: "Album/new-song.mp3")
        #expect(duplicateRelink.id == relink.id)
        #expect(try await database.relinkProposals().count == 1)
        let revisionBeforeApply = try await database.currentRevision()

        try await database.applyRelinkProposal(relink.id)

        #expect(try await database.relinkProposals().isEmpty)
        #expect(try await database.assetFingerprintCandidates().first(where: { $0.id == assetID })?.relativePath == "Album/new-song.mp3")
        #expect(try await database.currentRevision() == revisionBeforeApply + 1)

        let rejected = try await database.proposeRelink(assetID: assetID, proposedRelativePath: "Album/not-used.mp3")
        let revisionBeforeDiscard = try await database.currentRevision()
        try await database.discardRelinkProposal(rejected.id)

        #expect(try await database.relinkProposals().isEmpty)
        #expect(try await database.assetFingerprintCandidates().first(where: { $0.id == assetID })?.relativePath == "Album/new-song.mp3")
        #expect(try await database.currentRevision() == revisionBeforeDiscard)
    }

    @Test("Library Health identifies albums without selected front artwork")
    func missingFrontArtworkHealth() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Needs Cover"))
        #expect(try await database.libraryHealthIssues().map(\.kind) == [.missingArtwork])
        _ = try await database.addAlbumArtwork(albumID: album.id, localPath: "/art/cover.jpg", role: .front)
        #expect(try await database.libraryHealthIssues().isEmpty)
    }

    @Test("Creating an album can attach a selected front cover atomically")
    func albumCreationWithFrontArtwork() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()

        let album = try await database.createAlbum(
            .init(title: "Album with cover", hasCD: true),
            in: nil,
            frontArtworkPath: "/managed-artwork/cover.jpg",
            frontArtworkSource: "managed-musicbrainz-artwork"
        )

        let artwork = try await database.albumArtwork(albumID: album.id)
        #expect(artwork.count == 1)
        #expect(artwork.first?.role == .front)
        #expect(artwork.first?.localPath == "/managed-artwork/cover.jpg")
        #expect(artwork.first?.source == "managed-musicbrainz-artwork")
        #expect(artwork.first?.isSelected == true)
        #expect(try await database.currentRevision() == 1)
    }

    @Test("A deleted album can be permanently purged without touching active catalogue data")
    func permanentlyPurgeDeletedAlbum() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Discarded test import"))
        try await database.softDeleteAlbum(album.id)
        try await database.permanentlyDeleteAlbum(album.id)
        #expect(try await database.deletedAlbums().isEmpty)
        do {
            try await database.restoreAlbum(album.id)
            Issue.record("A permanently removed album must not be restorable.")
        } catch let error as DatabaseError {
            #expect(error == .notFound("Deleted album"))
        }
    }

    @Test("Albums can be soft-deleted, restored, and exported")
    func recoveryAndExport() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL()); try await database.migrate(); let album = try await database.createAlbum(.init(title: "Exported", editionLabel: "1980 version", hasCD: true)); try await database.softDeleteAlbum(album.id); #expect(try await database.albums().isEmpty); try await database.restoreAlbum(album.id); #expect(try await database.albums().map(\.id) == [album.id]); let object = try JSONSerialization.jsonObject(with: Data((try await database.catalogueExportJSON()).utf8)) as? [String: Any]; #expect(object?["format"] as? String == "music-library-json"); let rows = object?["albums"] as? [[String: Any]]; #expect(rows?.first?["editionLabel"] as? String == "1980 version"); #expect(rows?.first?["hasCD"] as? Bool == true); #expect(rows?.first?["hasDigital"] as? Bool == false); #expect(try await database.catalogueExportCSV().contains("\"1980 version\""))
    }

    @Test("Playlists preserve ordered track membership")
    func playlists() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Album"))
        let disc = try await database.createDisc(albumID: album.id, title: nil)
        let first = try await database.createTrack(discID: disc.id, draft: .init(title: "First"))
        let second = try await database.createTrack(discID: disc.id, draft: .init(title: "Second"))
        let playlist = try await database.createPlaylist(name: "Favourites")
        try await database.addTrack(second.id, to: playlist.id)
        try await database.addTrack(first.id, to: playlist.id)
        let originalItems = try await database.playlistItems(playlistID: playlist.id)
        #expect(originalItems.map(\.trackID) == [second.id, first.id])
        try await database.movePlaylistItem(originalItems[1].id, to: 1)
        #expect(try await database.playlistItems(playlistID: playlist.id).map(\.trackID) == [first.id, second.id])
        let movedItems = try await database.playlistItems(playlistID: playlist.id)
        try await database.removePlaylistItem(movedItems[1].id)
        #expect(try await database.playlistItems(playlistID: playlist.id).map(\.trackID) == [first.id])
        try await database.renamePlaylist(playlist.id, to: "Road trip")
        #expect(try await database.playlists().map(\.name) == ["Road trip"])
        try await database.deletePlaylist(playlist.id)
        #expect(try await database.playlists().isEmpty)
        #expect(try await database.deletedPlaylists().map(\.id) == [playlist.id])
        try await database.restorePlaylist(playlist.id)
        #expect(try await database.playlists().map(\.id) == [playlist.id])
        try await database.deletePlaylist(playlist.id)
        try await database.permanentlyDeletePlaylist(playlist.id)
        #expect(try await database.deletedPlaylists().isEmpty)
        let activity = try await database.recentCatalogueActivity(limit: 100)
        #expect(activity.contains { $0.entityType == "playlist" && $0.entityID == playlist.id.description && $0.fieldName == "name" && $0.newValue == "Favourites" })
        #expect(activity.contains { $0.entityType == "playlist" && $0.entityID == playlist.id.description && $0.fieldName == "name" && $0.oldValue == "Favourites" && $0.newValue == "Road trip" })
        #expect(activity.contains { $0.entityType == "playlist" && $0.entityID == playlist.id.description && $0.fieldName == "status" && $0.oldValue == "active" && $0.newValue == "deleted" })
        #expect(activity.contains { $0.entityType == "playlist" && $0.entityID == playlist.id.description && $0.fieldName == "status" && $0.oldValue == "deleted" && $0.newValue == "active" })
        #expect(activity.contains { $0.entityType == "playlist_item" && $0.fieldName == "track_id" && $0.newValue == first.id.description })
        #expect(activity.contains { $0.entityType == "playlist_item" && $0.fieldName == "position" && $0.oldValue == "2" && $0.newValue == "1" })
        #expect(activity.contains { $0.entityType == "playlist_item" && $0.fieldName == "track_id" && $0.newValue == nil })
    }

    @Test("Published catalogue contains ordered read-only disc and track rows")
    func publishedTrackRows() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let album = try await database.createAlbum(.init(title: "Published", rating: 4))
        let disc = try await database.createDisc(albumID: album.id, title: "Main")
        _ = try await database.createTrack(discID: disc.id, draft: .init(title: "First", durationMilliseconds: 1234, rating: 5))
        let object = try JSONSerialization.jsonObject(with: Data((try await database.catalogueExportJSON()).utf8)) as? [String: Any]
        let albums = try #require(object?["albums"] as? [[String: Any]])
        let discs = try #require(albums.first?["discs"] as? [[String: Any]])
        let tracks = try #require(discs.first?["tracks"] as? [[String: Any]])
        #expect(discs.first?["title"] as? String == "Main")
        #expect(albums.first?["rating"] as? Int == 4)
        #expect(tracks.first?["title"] as? String == "First")
        #expect(tracks.first?["rating"] as? Int == 5)
        #expect((tracks.first?["assets"] as? [[String: Any]])?.isEmpty == true)
    }

    @Test("Catalogue cleanup previews and removes only superseded or unreferenced records")
    func catalogueCleanup() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let root = try await database.createStorageRoot(.init(displayName: "Local", lastKnownPath: "/Music", bookmarkData: Data([1])))
        let firstBatch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        try await database.finishImportBatch(firstBatch.id, status: .completed)
        let secondBatch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Music")
        try await database.finishImportBatch(secondBatch.id, status: .completed)
        _ = try await database.createContributor(.init(name: "Never linked"))
        let cabinet = try await database.createLocation(.init(name: "Cabinet"))
        let protectedShelf = try await database.createLocation(.init(name: "Protected shelf", parentID: cabinet.id))
        let unusedCabinet = try await database.createLocation(.init(name: "Unused cabinet"))
        _ = try await database.createLocation(.init(name: "Unused shelf", parentID: unusedCabinet.id))
        _ = try await database.createAlbum(.init(title: "Physical album", hasCD: true, physicalLocationID: protectedShelf.id))
        let revisionBeforeCleanup = try await database.currentRevision()

        let preview = try await database.catalogueCleanupPreview()
        #expect(preview.supersededImportBatchCount == 1)
        #expect(preview.orphanContributorCount == 1)
        #expect(preview.unusedLocationCount == 2)
        #expect(preview.totalCount == 4)

        let result = try await database.performCatalogueCleanup(.init())
        #expect(result.removedImportBatchCount == 1)
        #expect(result.removedContributorCount == 1)
        #expect(result.removedLocationCount == 2)
        #expect(try await database.importBatches().count == 1)
        #expect(try await database.contributors().isEmpty)
        #expect(Set(try await database.locations().map(\.id)) == Set([cabinet.id, protectedShelf.id]))
        #expect(try await database.currentRevision() == revisionBeforeCleanup + 1)
        #expect(try await database.catalogueCleanupPreview().totalCount == 0)
    }

    @Test("Catalogue reset requires typed confirmation and preserves registered music folders")
    func catalogueReset() async throws {
        let database = try MusicDatabase(url: temporaryDatabaseURL())
        try await database.migrate()
        let root = try await database.createStorageRoot(.init(displayName: "NAS", lastKnownPath: "/Volumes/Music", bookmarkData: Data([1])))
        let location = try await database.createLocation(.init(name: "Shelf"))
        _ = try await database.createAlbum(.init(title: "Disposable", hasCD: true, physicalLocationID: location.id))
        _ = try await database.createContributor(.init(name: "Disposable contributor"))
        _ = try await database.createPlaylist(name: "Disposable playlist")
        let batch = try await database.createImportBatch(storageRootID: root.id, sourceDescription: "/Volumes/Music")
        try await database.finishImportBatch(batch.id, status: .completed)

        await #expect(throws: DatabaseError.invalidOperation("Type RESET exactly before clearing the catalogue.")) {
            try await database.resetCataloguePreservingStorageRoots(confirmation: "reset")
        }
        #expect(try await database.albums().count == 1)

        try await database.resetCataloguePreservingStorageRoots(confirmation: "RESET")
        #expect(try await database.storageRoots().map(\.id) == [root.id])
        #expect(try await database.albums().isEmpty)
        #expect(try await database.contributors().isEmpty)
        #expect(try await database.locations().isEmpty)
        #expect(try await database.playlists().isEmpty)
        #expect(try await database.importBatches().isEmpty)
    }

    private func temporaryDatabaseURL() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "MusicDatabaseTests-\(UUID().uuidString).sqlite")
    }
}
