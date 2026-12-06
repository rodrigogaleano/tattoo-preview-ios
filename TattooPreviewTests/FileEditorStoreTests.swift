import Foundation
import Testing
@testable import TattooPreview

struct FileEditorStoreTests {
    /// Com espaço no nome, como "Application Support": pega caminho que vaza codificado.
    private let directory = URL.temporaryDirectory.appending(path: "File Editor Store \(UUID().uuidString)")
    private var store: FileEditorStore { FileEditorStore(directory: directory) }

    private let first = SavedTattoo(
        id: UUID(),
        placement: TattooPlacement(uv: [0.2, 0.7], uvUnitsPerMeter: 0.4, width: 0.12, rotation: 1.2, opacity: 0.5)
    )
    private let second = SavedTattoo(
        id: UUID(),
        placement: TattooPlacement(uv: [0.6, 0.3], uvUnitsPerMeter: 0.5, width: 0.05, rotation: 0, opacity: 1),
        isExisting: true
    )

    private var state: EditorState {
        EditorState(avatar: AvatarConfiguration(weight: 0.4, skinTone: .typeV), tattoos: [first, second])
    }

    @Test func tattooSavedBeforeExistingFlagLoadsAsNew() throws {
        var json = try #require(try JSONSerialization.jsonObject(with: JSONEncoder().encode(second)) as? [String: Any])
        json["isExisting"] = nil

        let decoded = try JSONDecoder().decode(SavedTattoo.self, from: JSONSerialization.data(withJSONObject: json))

        #expect(decoded == SavedTattoo(id: second.id, placement: second.placement))
    }

    @Test func emptyDirectoryLoadsNothing() {
        #expect(store.load() == StoredEditor())
    }

    @Test func roundTripsStateAndArtworks() throws {
        let firstPNG = try TestImages.png(width: 8, height: 4)
        let secondPNG = try TestImages.png(width: 4, height: 8)

        try store.saveState(state)
        try store.saveArtwork(firstPNG, id: first.id)
        try store.saveArtwork(secondPNG, id: second.id)

        #expect(store.load() == StoredEditor(state: state, artworks: [first.id: firstPNG, second.id: secondPNG]))
    }

    @Test func missingArtworkIsLeftOut() throws {
        try store.saveState(state)
        try store.saveArtwork(try TestImages.png(width: 8, height: 4), id: first.id)

        #expect(Set(store.load().artworks.keys) == [first.id])
    }

    @Test func corruptedStateLoadsAsMissing() throws {
        try store.saveState(state)
        try Data("{ not json".utf8).write(to: directory.appending(path: "state.json"))

        #expect(store.load().state == nil)
    }

    @Test func deletingArtworkRemovesOnlyIt() throws {
        try store.saveState(state)
        try store.saveArtwork(try TestImages.png(width: 8, height: 4), id: first.id)
        try store.saveArtwork(try TestImages.png(width: 8, height: 4), id: second.id)

        try store.deleteArtwork(id: first.id)
        try store.deleteArtwork(id: first.id)

        #expect(Set(store.load().artworks.keys) == [second.id])
    }

    @Test func loadsLibraryArtworks() throws {
        let libraryID = UUID()
        let png = try TestImages.png(width: 8, height: 8)
        var withLibrary = state
        withLibrary.library = [libraryID]

        try store.saveState(withLibrary)
        try store.saveArtwork(png, id: libraryID)

        #expect(store.load().artworks[libraryID] == png)
    }
}
