import Foundation
import Testing
@testable import TattooPreview

@MainActor
struct EditorViewModelPlanTests {
    private func addTattoo(to viewModel: EditorViewModel, at uv: SIMD2<Float> = [0.3, 0.6]) async {
        await viewModel.importAndPick { try TestImages.png(width: 8, height: 8) }
        viewModel.tapBody(at: uv, uvUnitsPerMeter: 0.5)
    }

    @Test func newPlanStartsEmptyAndEndsEditing() async {
        let viewModel = EditorViewModel(store: InMemoryEditorStore(), backgroundRemover: KeepBackground())
        await addTattoo(to: viewModel)

        viewModel.addPlan()

        #expect(viewModel.plans.map(\.name) == ["Plano A", "Plano B"])
        #expect(viewModel.currentPlan.name == "Plano B")
        #expect(viewModel.tattoos.isEmpty)
        #expect(!viewModel.isEditingTattoo)
    }

    @Test func switchingPlansShowsEachPlansTattoos() async {
        let viewModel = EditorViewModel(store: InMemoryEditorStore(), backgroundRemover: KeepBackground())
        await addTattoo(to: viewModel)
        let planA = viewModel.currentPlan.id
        viewModel.addPlan()
        await addTattoo(to: viewModel, at: [0.7, 0.2])

        viewModel.selectPlan(planA)

        #expect(viewModel.tattoos.map(\.placement.uv) == [[0.3, 0.6]])
    }

    @Test func tappingOnlySelectsVisibleTattoos() async {
        let viewModel = EditorViewModel(store: InMemoryEditorStore(), backgroundRemover: KeepBackground())
        await addTattoo(to: viewModel)
        viewModel.addPlan()

        viewModel.tapBody(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)

        #expect(!viewModel.isEditingTattoo)
    }

    @Test func duplicatingSavesArtworkForCopies() async throws {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())
        await addTattoo(to: viewModel)

        viewModel.duplicateCurrentPlan()

        let copy = try #require(viewModel.tattoos.first)
        #expect(store.stored.artworks[copy.id] != nil)
        #expect(store.tattooArtworks.count == 2)
    }

    @Test func removingPlanDeletesItsArtworks() async {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())
        await addTattoo(to: viewModel)
        viewModel.addPlan()
        await addTattoo(to: viewModel, at: [0.7, 0.2])

        viewModel.removeCurrentPlan()

        #expect(viewModel.plans.count == 1)
        #expect(store.tattooArtworks.count == 1)
        #expect(store.stored.state?.plans.count == 1)
    }

    @Test func plansAndCurrentPlanAreRestored() async throws {
        let store = InMemoryEditorStore()
        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())
        await addTattoo(to: viewModel)
        viewModel.addPlan()
        viewModel.renamePlan(viewModel.currentPlan.id, to: "Costas")
        await addTattoo(to: viewModel, at: [0.7, 0.2])

        let restored = EditorViewModel(store: store, backgroundRemover: KeepBackground())

        #expect(restored.plans.map(\.name) == ["Plano A", "Costas"])
        #expect(restored.currentPlan.name == "Costas")
        #expect(restored.tattoos.map(\.placement.uv) == [[0.7, 0.2]])
    }

    @Test func saveFromBeforePlansLoadsIntoPlanA() throws {
        let saved = SavedTattoo(
            id: UUID(),
            placement: TattooPlacement(uv: [0.4, 0.5], uvUnitsPerMeter: 0.5, width: 0.1, rotation: 0, opacity: 1)
        )
        let json = #"{"avatar":{"weight":0,"skinTone":3},"tattoos":[{"id":"\#(saved.id)","#
            + #""placement":{"uv":[0.4,0.5],"uvUnitsPerMeter":0.5,"width":0.1,"rotation":0,"opacity":1}}]}"#
        let state = try JSONDecoder().decode(EditorState.self, from: Data(json.utf8))
        let store = InMemoryEditorStore(StoredEditor(
            state: state,
            artworks: [saved.id: try TestImages.png(width: 8, height: 8)]
        ))

        let viewModel = EditorViewModel(store: store, backgroundRemover: KeepBackground())

        #expect(state.plans.isEmpty)
        #expect(viewModel.plans.map(\.name) == ["Plano A"])
        #expect(viewModel.tattoos.map(\.id) == [saved.id])
    }
}
