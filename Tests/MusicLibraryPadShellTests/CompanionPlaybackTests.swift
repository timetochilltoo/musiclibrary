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

@MainActor
@Test("Slow audio startup leaves the current track active and only commits a successful open", arguments: OpenOutcome.allCases)
func pendingCompanionAudioOpen(outcome: OpenOutcome) async throws {
    let root = FileManager.default.temporaryDirectory.appending(path: "CompanionAudio-\(UUID())")
    let roots: [String: SMBRootAvailability] = ["music": .available(root)]
    let original = track(id: "current")
    let requested = track(id: "requested")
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
    #expect(await controller.play(original, roots: roots))
    let request = Task {
        await controller.play(requested, roots: roots) { trackID, _ in replaced.append(trackID) }
    }
    for await _ in started { break }

    #expect(controller.openingTitle == requested.title)
    #expect(controller.currentTrackID == original.id)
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
    #expect(starts == (outcome == .success ? 2 : 1))
    #expect(replaced == (outcome == .success ? [original.id] : []))
    #expect((controller.errorMessage != nil) == (outcome == .failure))
    controller.stop()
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
