import CoreGraphics
import Foundation
import Testing
@testable import TattooPreview

@MainActor
struct EditorViewModelPersistenceTests {
    private let avatar = AvatarConfiguration(weight: -0.5, skinTone: .typeVI)
    private let saved = SavedTattoo(
        id: UUID(),
        placement: TattooPlacement(uv: [0.4, 0.5], uvUnitsPerMeter: 0.5, width: 0.1, rotation: 0.3, opacity: 0.6),
        isExisting: true
    )

    private func addTattoo(to viewModel: EditorViewModel, at uv: SIMD2<Float> = [0.3, 0.6]) async {
        await viewModel.importAndPick { try TestImages.png(width: 8, height: 8) }
        viewModel.tapBody(at: uv, uvUnitsPerMeter: 0.5)
    }

    @Test func restoresSavedAvatarAndTattoos() throws {
        let store = InMemoryEditorStore(StoredEditor(
            state: EditorState(avatar: avatar, tattoos: [saved]),
            artworks: [saved.id: try TestImages.png(width: 8, height: 4)]
        ))

        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())

        #expect(viewModel.avatar == avatar)
        #expect(viewModel.tattoos.count == 1)
        #expect(viewModel.tattoos.first?.id == saved.id)
        #expect(viewModel.tattoos.first?.placement == saved.placement)
        #expect(viewModel.tattoos.first?.artwork.image.width == 8)
        #expect(viewModel.tattoos.first?.isExisting == true)
        #expect(!viewModel.isEditingTattoo)
    }

    @Test func dropsTattoosWithoutReadableArtwork() {
        let store = InMemoryEditorStore(StoredEditor(
            state: EditorState(avatar: avatar, tattoos: [saved]),
            artworks: [saved.id: Data("not an image".utf8)]
        ))

        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())

        #expect(viewModel.avatar == avatar)
        #expect(viewModel.tattoos.isEmpty)
    }

    @Test func pendingArtworkIsNotATattooYet() async {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())

        await viewModel.importAndPick { try TestImages.png(width: 8, height: 8) }

        #expect(store.stored.state?.tattoos == [])
        #expect(Set(store.stored.artworks.keys) == Set(viewModel.library.map(\.id)))
    }

    @Test func placingSavesReducedArtworkAndState() async throws {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())

        await viewModel.importAndPick { try TestImages.png(width: 2048, height: 1024) }
        viewModel.tapBody(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)

        let tattoo = try #require(viewModel.tattoos.first)
        let png = try #require(store.stored.artworks[tattoo.id])
        let image = try TattooImageDecoder.decode(png, maxPixelSize: 4096)
        #expect(image.width == TattooImageDecoder.maxPixelSize)
        #expect(store.stored.state?.tattoos == [
            SavedTattoo(id: tattoo.id, placement: tattoo.placement, planID: viewModel.currentPlan.id)
        ])
    }

    @Test func endEditingSavesEdits() async throws {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())
        await addTattoo(to: viewModel)
        viewModel.transformTattoo(magnification: 2, rotation: 0)
        viewModel.endTransform()

        viewModel.endEditing()

        let tattoo = try #require(viewModel.tattoos.first)
        #expect(store.stored.state?.tattoos.first?.placement == tattoo.placement)
    }

    @Test func switchingSelectionSavesEdits() async throws {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())
        await addTattoo(to: viewModel, at: [0.3, 0.6])
        await addTattoo(to: viewModel, at: [0.7, 0.2])
        viewModel.transformTattoo(magnification: 2, rotation: 0)
        viewModel.endTransform()

        viewModel.tapBody(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)

        #expect(store.stored.state?.tattoos.last?.placement == viewModel.tattoos.last?.placement)
    }

    @Test func saveStateStoresAvatar() {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())
        viewModel.avatar = avatar

        viewModel.saveState()

        #expect(store.stored.state == EditorState(
            avatar: avatar,
            tattoos: [],
            plans: viewModel.plans,
            currentPlanID: viewModel.currentPlan.id
        ))
    }

    @Test func removingDeletesSavedTattoo() async throws {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())
        await addTattoo(to: viewModel)

        viewModel.removeSelectedTattoo()

        #expect(store.tattooArtworks.isEmpty)
        #expect(store.stored.state?.tattoos.isEmpty == true)
    }

    @Test func saveFailureKeepsEditing() async {
        let store = InMemoryEditorStore()
        store.failsOnSave = true
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())

        await addTattoo(to: viewModel)

        #expect(viewModel.tattoos.count == 1)
        #expect(!viewModel.isShowingImportError)
    }

    @Test func markingAsExistingSavesState() async throws {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())
        await addTattoo(to: viewModel)

        viewModel.isSelectedTattooExisting = true

        #expect(store.stored.state?.tattoos.first?.isExisting == true)
    }

    @Test func studioHandleSurvivesReopening() {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())

        viewModel.studioHandle = "estudio.tinta"
        viewModel.saveState()

        #expect(EditorViewModel(store: store, backgroundRemover: KeepBackground()).studioHandle == "estudio.tinta")
    }

    @Test func savesWithoutStudioHandleOpenWithoutMark() throws {
        let json = Data(#"{"avatar": {"weight": 0, "skinTone": 3}}"#.utf8)

        let state = try JSONDecoder().decode(EditorState.self, from: json)

        #expect(state.studioHandle.isEmpty)
    }
}
