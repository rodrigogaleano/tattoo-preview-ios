import Foundation
import Testing
@testable import TattooPreview

@MainActor
struct ArtworkLibraryTests {
    private struct LoadFailure: Error {}

    private func png() throws -> Data {
        try TestImages.png(width: 8, height: 8)
    }

    @Test func importingSeveralAddsAllWithoutPlacing() async throws {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())
        let data = try png()

        await viewModel.importArtworks([{ data }, { data }, { data }])

        #expect(viewModel.library.count == 3)
        #expect(viewModel.tattoos.isEmpty)
        #expect(!viewModel.isAwaitingPlacement)
        #expect(!viewModel.isShowingImportError)
        #expect(store.stored.state?.library == viewModel.library.map(\.id))
        #expect(Set(store.stored.artworks.keys) == Set(viewModel.library.map(\.id)))
    }

    @Test func extractedArtworkIsSavedToTheLibrary() throws {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())
        let image = try TattooImageDecoder.decode(try png())

        viewModel.addToLibrary(image)

        #expect(viewModel.library.map(\.artwork.image) == [image])
        #expect(store.stored.state?.library == viewModel.library.map(\.id))
        #expect(store.stored.artworks.keys.contains(try #require(viewModel.library.first?.id)))
    }

    @Test func failedImageKeepsTheOthersAndShowsError() async throws {
        let viewModel = EditorViewModel(store: InMemoryEditorStore(), backgroundRemover: KeepBackground())
        let data = try png()

        await viewModel.importArtworks([{ data }, { throw LoadFailure() }, { Data("not an image".utf8) }, { data }])

        #expect(viewModel.library.count == 2)
        #expect(viewModel.isShowingImportError)
    }

    @Test func pickingAwaitsPlacementAndKeepsTheArtworkInTheLibrary() async throws {
        let viewModel = EditorViewModel(store: InMemoryEditorStore(), backgroundRemover: KeepBackground())
        let data = try png()
        await viewModel.importArtworks([{ data }])
        let item = try #require(viewModel.library.first)

        viewModel.pickFromLibrary(item.id)
        viewModel.tapBody(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)

        #expect(viewModel.tattoos.first?.artwork == item.artwork)
        #expect(viewModel.library == [item])
    }

    @Test func sameArtworkCanBePlacedTwice() async throws {
        let viewModel = EditorViewModel(store: InMemoryEditorStore(), backgroundRemover: KeepBackground())
        let data = try png()
        await viewModel.importArtworks([{ data }])
        let id = try #require(viewModel.library.first?.id)

        viewModel.pickFromLibrary(id)
        viewModel.tapBody(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)
        viewModel.pickFromLibrary(id)
        viewModel.tapBody(at: [0.7, 0.2], uvUnitsPerMeter: 0.5)

        #expect(viewModel.tattoos.count == 2)
    }

    @Test func removingKeepsPlacedTattoos() async throws {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())
        let data = try png()
        await viewModel.importArtworks([{ data }])
        let id = try #require(viewModel.library.first?.id)
        viewModel.pickFromLibrary(id)
        viewModel.tapBody(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)
        let tattoo = try #require(viewModel.tattoos.first)

        viewModel.removeFromLibrary(id)

        #expect(viewModel.library.isEmpty)
        #expect(viewModel.tattoos == [tattoo])
        #expect(store.stored.artworks[id] == nil)
        #expect(store.stored.artworks[tattoo.id] != nil)
        #expect(store.stored.state?.library == [])
    }

    @Test func libraryIsRestoredInOrder() async throws {
        let store = InMemoryEditorStore()
        let data = try png()
        let first = EditorViewModel(store: store, backgroundRemover: KeepBackground())
        await first.importArtworks([{ data }, { data }])

        let reopened = EditorViewModel(store: store, backgroundRemover: KeepBackground())

        #expect(reopened.library.map(\.id) == first.library.map(\.id))
    }

    @Test func savesBeforeTheLibraryOpenWithAnEmptyOne() throws {
        let encoded = try JSONEncoder().encode(EditorState(avatar: AvatarConfiguration(), library: [UUID()]))
        var json = try #require(try JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        json["library"] = nil

        let state = try JSONDecoder().decode(EditorState.self, from: JSONSerialization.data(withJSONObject: json))

        #expect(state.library.isEmpty)
    }
}

@MainActor
struct ArtworkBackgroundImportTests {
    @Test func importedArtworkGoesThroughBackgroundRemoval() async throws {
        let cutout = try TattooImageDecoder.decode(try TestImages.png(width: 4, height: 4))
        let viewModel = EditorViewModel(
            store: InMemoryEditorStore(),
            backgroundRemover: ReplaceBackground(result: cutout)
        )
        let data = try TestImages.png(width: 8, height: 8)

        await viewModel.importArtworks([{ data }])

        #expect(viewModel.library.first?.artwork.image === cutout)
    }
}
