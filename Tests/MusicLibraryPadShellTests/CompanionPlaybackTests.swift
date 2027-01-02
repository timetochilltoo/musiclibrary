import AVFoundation
import Foundation
import MusicReadOnlyClient
import Testing
@testable import MusicLibraryPadShell

enum OpenOutcome: CaseIterable, Sendable {
    case success
    case failure
    case cancelled
}

enum PlaybackExit: CaseIterable, Sendable {
    case decodeError
    case beforeProgress
    case unsuccessfulFinish
    case failedResume
    case completed
}

@MainActor
@Test("Companion playback reports the last usable position after an interruption", arguments: PlaybackExit.allCases)
func companionPlaybackEnd(exit: PlaybackExit) async throws {
    let root = FileManager.default.temporaryDirectory
    let roots: [String: SMBRootAvailability] = ["music": .available(root)]
    let item = track(id: "playing")
    let album = CompanionPlaybackAlbum(id: "edition", title: "Playing Album")
    var activePlayer: AVAudioPlayer?
    var allowStart = true
    let controller = CompanionPlaybackController(prepare: { _, _, position in
        let player = try AVAudioPlayer(data: resumableWave)
        if let position { player.currentTime = position }
        return PreparedCompanionAudio(player: player)
    }, start: { player in
        activePlayer = player
        return allowStart
    })
    let (events, stream) = AsyncStream<CompanionPlaybackEnd>.makeStream()
    let subscription = controller.playbackEnded.sink { stream.yield($0) }
    var ending: CompanionPlaybackEnding?
    let endingSubscription = controller.playbackEnding.sink { ending = $0 }
    defer {
        subscription.cancel()
        endingSubscription.cancel()
        stream.finish()
        controller.stop()
    }

    try #require(await controller.play(item, album: album, roots: roots))
    #expect(controller.currentAlbum == album)
    let original = try #require(activePlayer)
    if exit != .beforeProgress {
        original.currentTime = 4.5
        controller.samplePosition()
        original.currentTime = 0
    }

    switch exit {
    case .decodeError, .beforeProgress:
        controller.audioPlayerDecodeErrorDidOccur(original, error: CocoaError(.fileReadUnknown))
    case .unsuccessfulFinish:
        controller.audioPlayerDidFinishPlaying(original, successfully: false)
    case .failedResume:
        controller.togglePause()
        allowStart = false
        controller.togglePause()
    case .completed:
        controller.audioPlayerDidFinishPlaying(original, successfully: true)
    }

    var iterator = events.makeAsyncIterator()
    let event = await iterator.next()
    let expected: CompanionPlaybackEnd = exit == .completed
        ? .completed(trackID: item.id)
        : .interrupted(trackID: item.id, position: exit == .beforeProgress ? nil : 4.5)
    #expect(event == expected)
    #expect(ending?.albumID == album.id)
    #expect((ending?.continuationID != nil) == (exit == .completed))
    #expect(controller.currentTrackID == nil)
    #expect(controller.currentAlbum == nil)
    #expect(!controller.isPlaying)
    #expect((controller.errorMessage != nil) == (exit != .completed))

    if case .interrupted(_, let position) = event {
        allowStart = true
        #expect(await controller.play(item, roots: roots, resumingAt: position))
        #expect(controller.currentPosition == position)
        // A duplicate callback from the retired player must leave the retry active.
        controller.finishPlayback(playerID: ObjectIdentifier(original), completed: false)
        #expect(controller.isPlaying)
        #expect(controller.errorMessage == nil)
    }
}

enum ContinuationAction: CaseIterable, Sendable {
    case advance
    case stop
    case manualOpen
}

@MainActor
@Test("Only the current successful completion can start the next track", arguments: ContinuationAction.allCases)
func companionContinuation(action: ContinuationAction) async throws {
    let roots: [String: SMBRootAvailability] = ["music": .available(FileManager.default.temporaryDirectory)]
    let album = CompanionPlaybackAlbum(id: "edition", title: "Playing Album")
    let first = track(id: "first")
    let next = track(id: "next")
    let manual = track(id: "manual")
    var activePlayer: AVAudioPlayer?
    let controller = CompanionPlaybackController(prepare: { _, _, _ in
        PreparedCompanionAudio(player: try AVAudioPlayer(data: resumableWave))
    }, start: { player in
        activePlayer = player
        return true
    })
    var ending: CompanionPlaybackEnding?
    let subscription = controller.playbackEnding.sink { ending = $0 }
    defer {
        subscription.cancel()
        controller.stop()
    }

    try #require(await controller.play(first, album: album, roots: roots))
    let player = try #require(activePlayer)
    controller.finishPlayback(playerID: ObjectIdentifier(player), completed: true)
    let continuationID = try #require(ending?.continuationID)

    switch action {
    case .advance: break
    case .stop: controller.stop()
    case .manualOpen: try #require(await controller.play(manual, album: album, roots: roots))
    }

    #expect(await controller.play(next, album: album, roots: roots, afterCompletion: continuationID) == (action == .advance))
    let expectedTrackID = action == .advance ? next.id : action == .manualOpen ? manual.id : nil
    #expect(controller.currentTrackID == expectedTrackID)
    #expect(!(await controller.play(next, album: album, roots: roots, afterCompletion: continuationID)))
}

@MainActor
@Test("Pausing saves the active track position and resuming leaves it alone")
func companionPauseSavesPosition() async throws {
    let item = track(id: "playing")
    let roots: [String: SMBRootAvailability] = ["music": .available(FileManager.default.temporaryDirectory)]
    var activePlayer: AVAudioPlayer?
    let controller = CompanionPlaybackController(prepare: { _, _, position in
        let player = try AVAudioPlayer(data: resumableWave)
        if let position { player.currentTime = position }
        return PreparedCompanionAudio(player: player)
    }, start: { player in
        activePlayer = player
        return true
    })
    defer { controller.stop() }

    var times: [CompanionPlaybackTime?] = []
    let subscription = controller.playbackTime.sink { times.append($0) }
    defer { subscription.cancel() }
    var savedPositions: [String: TimeInterval] = [:]
    var saveCount = 0
    let save: (String, TimeInterval) -> Void = { id, position in
        savedPositions[id] = position
        saveCount += 1
    }
    controller.togglePause(onPaused: save)
    #expect(saveCount == 0)

    try #require(await controller.play(item, roots: roots))
    let sessionID = try #require((times.last ?? nil)?.sessionID)
    let startTime = CompanionPlaybackTime(sessionID: sessionID, elapsed: 0, duration: 6)
    let pausedTime = CompanionPlaybackTime(sessionID: sessionID, elapsed: 2.5, duration: 6)
    #expect(times == [nil, startTime])
    let player = try #require(activePlayer)
    player.currentTime = 1.25
    controller.samplePosition()
    controller.samplePosition()
    let firstTick = CompanionPlaybackTime(sessionID: sessionID, elapsed: 1.25, duration: 6)
    #expect(times == [nil, startTime, firstTick])
    player.currentTime = 2.5
    controller.togglePause(onPaused: save)
    #expect(!controller.isPlaying)
    #expect(savedPositions == [item.id: 2.5])
    #expect(saveCount == 1)
    controller.samplePosition()
    #expect(times == [nil, startTime, firstTick, pausedTime])

    controller.togglePause(onPaused: save)
    #expect(controller.isPlaying)
    #expect(saveCount == 1)
    #expect(times == [nil, startTime, firstTick, pausedTime])

    try #require(await controller.play(track(id: "replacement"), roots: roots, resumingAt: 4.5))
    let replacementID = try #require((times.last ?? nil)?.sessionID)
    #expect(replacementID != sessionID)
    let replacementTime = CompanionPlaybackTime(sessionID: replacementID, elapsed: 4.5, duration: 6)
    #expect(times == [nil, startTime, firstTick, pausedTime, nil, replacementTime])
    controller.stop()
    #expect(times == [nil, startTime, firstTick, pausedTime, nil, replacementTime, nil])
}

@MainActor
@Test("Now Playing follows transport changes and saves system pauses and seeks", arguments: [false, true])
func companionNowPlaying(useToggle: Bool) async throws {
    let item = track(id: "playing")
    let album = CompanionPlaybackAlbum(id: "edition", title: "Playing Album", artist: "Fixture Ensemble")
    let roots: [String: SMBRootAvailability] = ["music": .available(FileManager.default.temporaryDirectory)]
    var activePlayer: AVAudioPlayer?
    let controller = CompanionPlaybackController(prepare: { _, _, position in
        let player = try AVAudioPlayer(data: resumableWave)
        player.currentTime = position ?? 0
        return PreparedCompanionAudio(player: player)
    }, start: { player in
        activePlayer = player
        return true
    })
    defer { controller.stop() }

    var updates: [CompanionNowPlaying?] = []
    var savedPositions: [String: TimeInterval] = [:]
    var time: CompanionPlaybackTime?
    let metadataSubscription = controller.nowPlaying.sink { updates.append($0) }
    let positionSubscription = controller.systemResumePositions.sink { savedPositions[$0.trackID] = $0.position }
    let timeSubscription = controller.playbackTime.sink { time = $0 }
    defer {
        metadataSubscription.cancel()
        positionSubscription.cancel()
        timeSubscription.cancel()
    }

    try #require(await controller.play(item, album: album, roots: roots, resumingAt: 1.25))
    let sessionID = try #require(time?.sessionID)
    let playing = CompanionNowPlaying(sessionID: sessionID, title: item.title, albumTitle: album.title,
                                      albumArtist: "Fixture Ensemble",
                                      elapsed: 1.25, duration: 6, isPlaying: true)
    #expect(updates == [nil, playing])
    let player = try #require(activePlayer)
    player.currentTime = 2.5
    controller.samplePosition()
    #expect(updates == [nil, playing])

    controller.togglePlayingFromSystem(sessionID: UUID())
    #expect(updates == [nil, playing])
    #expect(savedPositions.isEmpty)
    if useToggle {
        controller.togglePlayingFromSystem(sessionID: sessionID)
    } else {
        controller.setPlayingFromSystem(false)
        controller.setPlayingFromSystem(false)
    }
    let paused = CompanionNowPlaying(sessionID: sessionID, title: item.title, albumTitle: album.title,
                                      albumArtist: "Fixture Ensemble",
                                     elapsed: 2.5, duration: 6, isPlaying: false)
    #expect(updates == [nil, playing, paused])
    #expect(savedPositions == [item.id: 2.5])

    controller.seekFromSystem(to: 1, sessionID: UUID())
    #expect(updates == [nil, playing, paused])
    controller.seekFromSystem(to: 1, sessionID: sessionID)
    #expect((updates.last ?? nil)?.elapsed == 1)
    #expect((updates.last ?? nil)?.isPlaying == false)
    #expect(savedPositions == [item.id: 1])
    if useToggle {
        controller.togglePlayingFromSystem(sessionID: sessionID)
    } else {
        controller.setPlayingFromSystem(true)
    }
    #expect((updates.last ?? nil)?.isPlaying == true)
    #expect((updates.last ?? nil)?.elapsed == 1)
    #expect(savedPositions == [item.id: 1])
    controller.seekFromSystem(to: 0, sessionID: sessionID)
    #expect((updates.last ?? nil)?.elapsed == 0)
    #expect(savedPositions.isEmpty)
    controller.finishPlayback(playerID: ObjectIdentifier(player), completed: true)
    #expect((updates.last ?? nil) == nil)
    #expect(updates.count == 7)
    #expect(updates.compactMap { $0 }.allSatisfy { $0.albumArtist == "Fixture Ensemble" })
}

@MainActor
@Test("Now Playing clears the previous album artist when the next album has no credit", arguments: [nil, "  \n"] as [String?])
func companionNowPlayingMissingArtist(missingCredit: String?) async throws {
    let item = track(id: "playing")
    let roots: [String: SMBRootAvailability] = ["music": .available(FileManager.default.temporaryDirectory)]
    let controller = CompanionPlaybackController(prepare: { _, _, _ in
        PreparedCompanionAudio(player: try AVAudioPlayer(data: resumableWave))
    }, start: { _ in true })
    defer { controller.stop() }

    var metadata: CompanionNowPlaying?
    let subscription = controller.nowPlaying.sink { metadata = $0 }
    defer { subscription.cancel() }

    let credited = ReadOnlyAlbum(id: "credited", title: "Credited", hasCD: false,
                                 hasDigital: true, albumArtist: "  Duo & Ensemble  ")
    try #require(await controller.play(item, album: CompanionPlaybackAlbum(credited), roots: roots, resumingAt: nil))
    #expect(metadata?.albumArtist == "Duo & Ensemble")

    let uncredited = ReadOnlyAlbum(id: "uncredited", title: "Uncredited", hasCD: false,
                                   hasDigital: true, albumArtist: missingCredit)
    try #require(await controller.play(item, album: CompanionPlaybackAlbum(uncredited), roots: roots, resumingAt: nil))
    #expect(metadata?.albumTitle == uncredited.displayTitle)
    #expect(metadata?.albumArtist == nil)
}

@MainActor
@Test("A queued system track command cannot act on a replacement session")
func companionSystemTrackStep() async throws {
    let album = CompanionPlaybackAlbum(id: "edition", title: "Album")
    let current = track(id: "current")
    let next = track(id: "next")
    let roots: [String: SMBRootAvailability] = ["music": .available(FileManager.default.temporaryDirectory)]
    let controller = CompanionPlaybackController(prepare: { _, _, _ in
        PreparedCompanionAudio(player: try AVAudioPlayer(data: resumableWave))
    }, start: { _ in true })
    defer { controller.stop() }
    var steps: [CompanionTrackDirection] = []
    let subscription = controller.systemTrackSteps.sink { steps.append($0.direction) }
    defer { subscription.cancel() }

    try #require(await controller.play(current, album: album, roots: roots))
    let sessionID = try #require(controller.activeSessionID)
    controller.stepFromSystem(.next, sessionID: sessionID)
    #expect(steps == [.next])

    try #require(await controller.play(current, album: album, roots: roots))
    let replacementID = try #require(controller.activeSessionID)
    controller.stepFromSystem(.previous, sessionID: sessionID)
    #expect(steps == [.next])
    #expect(!(await controller.play(next, album: album, roots: roots, replacingSessionID: sessionID)))
    #expect(controller.activeSessionID == replacementID)

    controller.stepFromSystem(.previous, sessionID: replacementID)
    #expect(steps == [.next, .previous])
    #expect(await controller.play(next, album: album, roots: roots, replacingSessionID: replacementID))
    #expect(controller.currentTrackID == next.id)
}

@MainActor
@Test("An audio interruption preserves the sampled playhead and cancels a pending replacement")
func companionAudioInterruption() async throws {
    let roots: [String: SMBRootAvailability] = ["music": .available(FileManager.default.temporaryDirectory)]
    let item = track(id: "current")
    let replacement = track(id: "replacement")
    let (opening, openingSignal) = AsyncStream<Void>.makeStream()
    let (release, releaseSignal) = AsyncStream<Void>.makeStream()
    var activePlayer: AVAudioPlayer?
    let controller = CompanionPlaybackController(prepare: { url, _, _ in
        if url.lastPathComponent == "replacement.wav" {
            openingSignal.yield(())
            for await _ in release { break }
        }
        return PreparedCompanionAudio(player: try AVAudioPlayer(data: resumableWave))
    }, start: { player in
        activePlayer = player
        return true
    })
    defer {
        releaseSignal.finish()
        openingSignal.finish()
        controller.stop()
    }
    var saves: [TimeInterval] = []
    var metadata: CompanionNowPlaying?
    let pauseSubscription = controller.systemResumePositions.sink { if let position = $0.position { saves.append(position) } }
    let metadataSubscription = controller.nowPlaying.sink { metadata = $0 }
    defer {
        pauseSubscription.cancel()
        metadataSubscription.cancel()
    }

    try #require(await controller.play(item, roots: roots))
    let player = try #require(activePlayer)
    player.currentTime = 2.5
    controller.samplePosition()
    player.currentTime = 0
    let pending = Task { await controller.play(replacement, roots: roots) }
    for await _ in opening { break }

    controller.audioSessionWasInterrupted()
    controller.audioSessionWasInterrupted()
    #expect(controller.isCancellingOpening)
    #expect(saves == [2.5])
    #expect(metadata?.isPlaying == false)
    #expect(metadata?.elapsed == 2.5)
    releaseSignal.finish()
    #expect(!(await pending.value))
    #expect(controller.currentTrackID == item.id)
    #expect(!controller.isPlaying)
    controller.togglePause()
    #expect(controller.isPlaying)
    #expect(player.currentTime == 2.5)
}

@MainActor
@Test("Stop saves the active position before clearing the player", arguments: [false, true])
func companionStopSavesPosition(paused: Bool) async throws {
    let item = track(id: "playing")
    let roots: [String: SMBRootAvailability] = ["music": .available(FileManager.default.temporaryDirectory)]
    let controller = CompanionPlaybackController(prepare: { _, _, position in
        let player = try AVAudioPlayer(data: resumableWave)
        player.currentTime = position ?? 0
        return PreparedCompanionAudio(player: player)
    }, start: { _ in true })
    defer { controller.stop() }

    var savedPositions: [String: TimeInterval] = [:]
    var hasCompletion = false
    let subscription = controller.playbackEnded.sink { _ in hasCompletion = true }
    defer { subscription.cancel() }
    try #require(await controller.play(item, roots: roots, resumingAt: 2.5))
    if paused { controller.togglePause() }
    controller.stop { id, position in
        #expect(controller.currentTrackID == id)
        savedPositions[id] = position
    }
    #expect(savedPositions == [item.id: 2.5])
    #expect(controller.currentTrackID == nil)
    #expect(!controller.isPlaying)
    #expect(!hasCompletion)

    try #require(await controller.play(item, roots: roots))
    controller.stop { id, position in savedPositions[id] = position }
    #expect(savedPositions.isEmpty)
    controller.stop { _, _ in Issue.record("An idle player has no position to save") }
}

@MainActor
@Test("System Stop saves the active position and ignores a retired session")
func companionSystemStop() async throws {
    let item = track(id: "playing")
    let roots: [String: SMBRootAvailability] = ["music": .available(FileManager.default.temporaryDirectory)]
    let controller = CompanionPlaybackController(prepare: { _, _, position in
        let player = try AVAudioPlayer(data: resumableWave)
        player.currentTime = position ?? 0
        return PreparedCompanionAudio(player: player)
    }, start: { _ in true })
    defer { controller.stop() }

    var savedIDs: [String] = []
    var savedPositions: [TimeInterval?] = []
    let saves = controller.systemResumePositions.sink { update in
        savedIDs.append(update.trackID)
        savedPositions.append(update.position)
    }
    var metadata: CompanionNowPlaying?
    let nowPlaying = controller.nowPlaying.sink { metadata = $0 }
    defer {
        saves.cancel()
        nowPlaying.cancel()
    }

    try #require(await controller.play(item, roots: roots))
    let retiredID = try #require(controller.activeSessionID)
    try #require(await controller.play(item, roots: roots, resumingAt: 2.5))
    let sessionID = try #require(controller.activeSessionID)
    #expect(sessionID != retiredID)
    controller.stopFromSystem(sessionID: retiredID)
    #expect(controller.activeSessionID == sessionID)
    #expect(savedIDs.isEmpty)

    controller.togglePause()
    controller.stopFromSystem(sessionID: sessionID)
    #expect(savedIDs == [item.id])
    #expect(savedPositions == [2.5])
    #expect(controller.activeSessionID == nil)
    #expect(metadata == nil)

    controller.stopFromSystem(sessionID: sessionID)
    #expect(savedIDs == [item.id])
}

@MainActor
@Test("Seeking saves the new position, preserves pause and ignores a retired session")
func companionSeek() async throws {
    let item = track(id: "playing")
    let roots: [String: SMBRootAvailability] = ["music": .available(FileManager.default.temporaryDirectory)]
    let controller = CompanionPlaybackController(prepare: { _, _, _ in
        PreparedCompanionAudio(player: try AVAudioPlayer(data: resumableWave))
    }, start: { _ in true })
    defer { controller.stop() }

    var time: CompanionPlaybackTime?
    let subscription = controller.playbackTime.sink { time = $0 }
    defer { subscription.cancel() }
    var savedIDs: [String] = []
    var savedPositions: [TimeInterval?] = []
    let save: (String, TimeInterval?) -> Void = { id, position in
        savedIDs.append(id)
        savedPositions.append(position)
    }

    try #require(await controller.play(item, roots: roots))
    let sessionID = try #require(time?.sessionID)
    controller.seek(to: 4, sessionID: sessionID, onSeek: save)
    #expect(controller.isPlaying)
    controller.togglePause()
    controller.seek(to: 1.25, sessionID: sessionID, onSeek: save)
    #expect(!controller.isPlaying)
    #expect(time?.elapsed == 1.25)
    #expect(controller.currentPosition == 1.25)
    controller.seek(to: -.infinity, sessionID: sessionID, onSeek: save)
    controller.seek(to: -1, sessionID: sessionID, onSeek: save)
    #expect(time?.elapsed == 0)
    #expect(controller.currentPosition == nil)
    controller.seek(to: 99, sessionID: sessionID, onSeek: save)
    #expect(time?.elapsed == 5.9)
    #expect(savedPositions == [4, 1.25, nil, 5.9])
    #expect(savedIDs == Array(repeating: item.id, count: 4))

    try #require(await controller.play(item, roots: roots))
    controller.seek(to: 2, sessionID: sessionID, onSeek: save)
    #expect(time?.elapsed == 0)
    #expect(savedIDs.count == 4)
}

@MainActor
@Test("Slow audio startup leaves the current track active and only commits a successful open", arguments: OpenOutcome.allCases)
func pendingCompanionAudioOpen(outcome: OpenOutcome) async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: "CompanionAudio-\(UUID())")
    let roots: [String: SMBRootAvailability] = ["music": .available(root)]
    let original = track(id: "current")
    let requested = track(id: "requested")
    let originalAlbum = CompanionPlaybackAlbum(id: "first-edition", title: "Same Title")
    let requestedAlbum = CompanionPlaybackAlbum(id: "second-edition", title: "Same Title")
    let (started, signal) = AsyncStream<Void>.makeStream()
    let (resume, release) = AsyncStream<Void>.makeStream()
    defer { release.finish() }
    var starts = 0
    var replaced: [String] = []
    let controller = CompanionPlaybackController(prepare: { url, _, _ in
        if url.lastPathComponent == "requested.wav" {
            signal.yield(())
            signal.finish()
            for await _ in resume { break }
            if outcome == .failure { throw CocoaError(.fileReadNoSuchFile) }
        }
        return PreparedCompanionAudio(player: try AVAudioPlayer(data: silentWave))
    }, start: { _ in
        starts += 1
        return true
    })
    #expect(await controller.play(original, album: originalAlbum, roots: roots))
    let request = Task {
        await controller.play(requested, album: requestedAlbum, roots: roots) { trackID, _ in replaced.append(trackID) }
    }
    for await _ in started { break }

    #expect(controller.openingTitle == requested.title)
    #expect(controller.currentTrackID == original.id)
    #expect(controller.currentAlbum == originalAlbum)
    #expect(controller.isPlaying)
    #expect(!(await controller.play(requested, roots: roots)))
    #expect(starts == 1)
    #expect(replaced.isEmpty)
    if outcome == .cancelled {
        controller.cancelOpening()
        #expect(controller.isCancellingOpening)
        #expect(!(await controller.play(requested, roots: roots)))
    }
    release.finish()

    #expect(await request.value == (outcome == .success))
    #expect(controller.openingTitle == nil)
    #expect(!controller.isCancellingOpening)
    #expect(controller.currentTrackID == (outcome == .success ? requested.id : original.id))
    #expect(controller.currentAlbum == (outcome == .success ? requestedAlbum : originalAlbum))
    #expect(starts == (outcome == .success ? 2 : 1))
    #expect(replaced == (outcome == .success ? [original.id] : []))
    #expect((controller.errorMessage != nil) == (outcome == .failure))
    controller.stop()
    #expect(controller.currentAlbum == nil)
}

@Test("Play Disc starts at the first track with mapped audio in published order")
func companionDiscFirstTrack() {
    let root = FileManager.default.temporaryDirectory
    let roots: [String: SMBRootAvailability] = ["music": .available(root), "offline": .offline]
    let physical = ReadOnlyTrack(id: "physical", number: 1, title: "Physical")
    let offline = ReadOnlyTrack(id: "offline", number: 2, title: "Offline", assets: [
        .init(storageRootID: "offline", relativePath: "track.wav", availability: "available")
    ])
    let firstMapped = track(id: "first-mapped")
    let disc = ReadOnlyDisc(id: "disc", number: 1, tracks: [physical, offline, firstMapped, track(id: "later")])

    #expect(disc.firstMappedTrack(using: roots) == firstMapped)
    #expect(disc.firstMappedTrack(using: [:]) == nil)
    #expect(ReadOnlyDisc(id: "empty", number: 2).firstMappedTrack(using: roots) == nil)
}

@Test("Previous and Next skip unavailable tracks and stop at disc boundaries")
func companionDiscNeighbors() {
    let root = FileManager.default.temporaryDirectory
    let roots: [String: SMBRootAvailability] = ["music": .available(root)]
    let first = track(id: "first")
    let second = track(id: "second")
    let last = track(id: "last")
    let unmapped = ReadOnlyTrack(id: "unmapped", number: 2, title: "Unmapped", assets: [
        .init(storageRootID: "offline", relativePath: "track.wav", availability: "available")
    ])
    let physical = ReadOnlyTrack(id: "physical", number: 4, title: "Physical")
    let album = ReadOnlyAlbum(id: "edition", title: "Edition", hasCD: true, hasDigital: true, discs: [
        .init(id: "disc-1", number: 1, tracks: [first, unmapped, second, physical, last]),
        .init(id: "disc-4", number: 4, tracks: [track(id: "other-disc")])
    ])

    let middle = CompanionDiscNeighbors(album: album, trackID: second.id, roots: roots)
    #expect(middle.previous == first)
    #expect(middle.next == last)
    #expect(middle.discNumber == 1)
    #expect(CompanionDiscNeighbors(album: album, trackID: first.id, roots: roots).previous == nil)
    #expect(CompanionDiscNeighbors(album: album, trackID: last.id, roots: roots).next == nil)
    let otherDisc = CompanionDiscNeighbors(album: album, trackID: "other-disc", roots: roots)
    #expect(otherDisc.previous == nil)
    #expect(otherDisc.discNumber == 4)
    let removedTrack = CompanionDiscNeighbors(album: album, trackID: "removed", roots: roots)
    #expect(removedTrack.next == nil)
    #expect(removedTrack.discNumber == nil)
    #expect(CompanionDiscNeighbors(album: album, trackID: second.id, roots: [:]).next == nil)
    let singleDisc = ReadOnlyAlbum(id: "single", title: "Single Disc", hasCD: true, hasDigital: true,
                                   discs: [.init(id: "disc-1", number: 1, tracks: [first])])
    #expect(CompanionDiscNeighbors(album: singleDisc, trackID: first.id, roots: roots).discNumber == nil)
}

@Test("The background loader refuses a symlink to audio outside the selected root")
func companionAudioOpeningStaysInsideRoot() async throws {
    let base = FileManager.default.temporaryDirectory.appending(path: "CompanionAudioRoot-\(UUID())")
    defer { try? FileManager.default.removeItem(at: base) }
    let root = base.appending(path: "Selected")
    let outside = base.appending(path: "Outside.wav")
    let link = root.appending(path: "Link.wav")
    try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    try silentWave.write(to: outside)
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: outside)
    await #expect(throws: CocoaError.self) {
        _ = try await PreparedCompanionAudio.load(url: link, root: root, position: nil)
    }
}

private func track(id: String) -> ReadOnlyTrack {
    ReadOnlyTrack(id: id, number: 1, title: id, assets: [
        .init(storageRootID: "music", relativePath: "\(id).wav", availability: "available")
    ])
}

// One silent 16-bit PCM sample, 8 kHz, mono.
private let silentWave = Data([
    82, 73, 70, 70, 38, 0, 0, 0, 87, 65, 86, 69, 102, 109, 116, 32,
    16, 0, 0, 0, 1, 0, 1, 0, 64, 31, 0, 0, 128, 62, 0, 0,
    2, 0, 16, 0, 100, 97, 116, 97, 2, 0, 0, 0, 0, 0
])

// Six seconds of silent PCM for testing positions near the end of a track.
private let resumableWave = Data([
    82, 73, 70, 70, 36, 119, 1, 0, 87, 65, 86, 69, 102, 109, 116, 32,
    16, 0, 0, 0, 1, 0, 1, 0, 64, 31, 0, 0, 128, 62, 0, 0,
    2, 0, 16, 0, 100, 97, 116, 97, 0, 119, 1, 0
]) + Data(repeating: 0, count: 96_000)
