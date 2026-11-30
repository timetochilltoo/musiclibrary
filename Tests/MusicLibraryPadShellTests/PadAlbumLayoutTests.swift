import SwiftUI
import Testing
@testable import MusicLibraryPadShell

@Test("Automatic album layout adapts while explicit grid and list selections override it")
func companionAlbumLayout() {
    #expect(PadAlbumLayout.automatic.usesGrid(in: .regular, dynamicType: .large))
    #expect(!PadAlbumLayout.automatic.usesGrid(in: .compact, dynamicType: .large))
    #expect(!PadAlbumLayout.automatic.usesGrid(in: .regular, dynamicType: .accessibility3))
    #expect(PadAlbumLayout.grid.usesGrid(in: .compact, dynamicType: .accessibility3))
    #expect(!PadAlbumLayout.list.usesGrid(in: .regular, dynamicType: .large))
    #expect(PadAlbumLayout(rawValue: "list") == .list)
}
