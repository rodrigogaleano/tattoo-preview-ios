import CoreGraphics
import Foundation
import Testing
@testable import TattooPreview

@MainActor
struct EditorViewModelPersistenceTests {
    private let avatar = AvatarConfiguration(weight: -0.5, skinTone: .typeVI)
    private let placement = TattooPlacement(
        uv: [0.4, 0.5], uvUnitsPerMeter: 0.5, width: 0.1, rotation: 0.3, opacity: 0.6
    )

    @Test func restoresSavedAvatarArtworkAndPlacement() throws {
        let store = InMemoryEditorStore(StoredEditor(
            state: EditorState(avatar: avatar, placement: placement),
            artworkPNG: try TestImages.png(width: 8, height: 4)
        ))

        let viewModel = EditorViewModel(store: store)

        #expect(viewModel.avatar == avatar)
        #expect(viewModel.artwork?.image.width == 8)
        #expect(viewModel.placement == placement)
        #expect(!viewModel.isEditingTattoo)
    }

    @Test func dropsPlacementWithoutReadableArtwork() {
        let store = InMemoryEditorStore(StoredEditor(
            state: EditorState(avatar: avatar, placement: placement),
            artworkPNG: Data("not an image".utf8)
        ))

        let viewModel = EditorViewModel(store: store)

        #expect(viewModel.avatar == avatar)
        #expect(viewModel.artwork == nil)
        #expect(viewModel.placement == nil)
    }

    @Test func importSavesReducedArtwork() async throws {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store)

        await viewModel.importTattoo { try TestImages.png(width: 2048, height: 1024) }

        let png = try #require(store.stored.artworkPNG)
        let saved = try TattooImageDecoder.decode(png, maxPixelSize: 4096)
        #expect(saved.width == TattooImageDecoder.maxPixelSize)
        #expect(store.stored.state?.placement == nil)
    }

    @Test func endEditingSavesPlacement() async throws {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store)
        await viewModel.importTattoo { try TestImages.png(width: 8, height: 8) }
        viewModel.placeTattoo(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)

        viewModel.endEditing()

        #expect(store.stored.state?.placement == viewModel.placement)
    }

    @Test func saveStateStoresAvatar() {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store)
        viewModel.avatar = avatar

        viewModel.saveState()

        #expect(store.stored.state == EditorState(avatar: avatar, placement: nil))
    }

    @Test func removingClearsSavedTattoo() async throws {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store)
        await viewModel.importTattoo { try TestImages.png(width: 8, height: 8) }
        viewModel.placeTattoo(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)

        viewModel.removeTattoo()

        #expect(store.stored.artworkPNG == nil)
        #expect(store.stored.state?.placement == nil)
    }

    @Test func saveFailureKeepsEditing() async throws {
        let store = InMemoryEditorStore()
        store.failsOnSave = true
        let viewModel = EditorViewModel(store: store)

        await viewModel.importTattoo { try TestImages.png(width: 8, height: 8) }

        #expect(viewModel.artwork != nil)
        #expect(!viewModel.isShowingImportError)
    }
}
