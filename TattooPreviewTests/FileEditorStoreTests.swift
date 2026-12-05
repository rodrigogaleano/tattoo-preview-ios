import Foundation
import Testing
@testable import TattooPreview

struct FileEditorStoreTests {
    private let directory = URL.temporaryDirectory.appending(path: "FileEditorStoreTests-\(UUID().uuidString)")
    private var store: FileEditorStore { FileEditorStore(directory: directory) }

    private let state = EditorState(
        avatar: AvatarConfiguration(weight: 0.4, skinTone: .typeV),
        placement: TattooPlacement(uv: [0.2, 0.7], uvUnitsPerMeter: 0.4, width: 0.12, rotation: 1.2, opacity: 0.5)
    )

    @Test func emptyDirectoryLoadsNothing() {
        #expect(store.load() == StoredEditor())
    }

    @Test func roundTripsStateAndArtwork() throws {
        let png = try TestImages.png(width: 8, height: 4)

        try store.saveState(state)
        try store.saveArtwork(png)

        #expect(store.load() == StoredEditor(state: state, artworkPNG: png))
    }

    @Test func corruptedStateLoadsAsMissing() throws {
        try store.saveState(state)
        try Data("{ not json".utf8).write(to: directory.appending(path: "state.json"))

        #expect(store.load().state == nil)
    }

    @Test func savingNilArtworkDeletesIt() throws {
        try store.saveArtwork(try TestImages.png(width: 8, height: 4))

        try store.saveArtwork(nil)
        try store.saveArtwork(nil)

        #expect(store.load().artworkPNG == nil)
    }
}
