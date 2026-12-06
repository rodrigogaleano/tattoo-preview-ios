import Foundation
import Testing
@testable import TattooPreview

/// Tatuagem marcada como "já tenho": travada para edição e remoção.
@MainActor
struct ExistingTattooTests {
    private func placedViewModel() async throws -> EditorViewModel {
        let viewModel = EditorViewModel(store: InMemoryEditorStore(), backgroundRemover: KeepBackground())
        let data = try TestImages.png(width: 8, height: 8)
        await viewModel.importAndPick { data }
        viewModel.tapBody(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)
        return viewModel
    }

    @Test func newTattooIsNotExisting() async throws {
        let viewModel = try await placedViewModel()

        #expect(!viewModel.isSelectedTattooExisting)
        #expect(viewModel.tattoos.first?.isExisting == false)
    }

    @Test func markingAsExistingLocksGestures() async throws {
        let viewModel = try await placedViewModel()
        let placement = try #require(viewModel.selectedTattoo?.placement)

        viewModel.isSelectedTattooExisting = true
        viewModel.dragTattoo(from: [0.3, 0.6], to: [0.5, 0.5], uvUnitsPerMeter: 0.5)
        viewModel.transformTattoo(magnification: 2, rotation: 1)
        viewModel.opacityEditingChanged(true)
        viewModel.tattooOpacity = 0.3

        #expect(viewModel.tattoos.first?.isExisting == true)
        #expect(viewModel.selectedTattoo?.placement == placement)
        #expect(!viewModel.isInteracting)
    }

    @Test func existingTattooCannotBeRemoved() async throws {
        let viewModel = try await placedViewModel()
        viewModel.isSelectedTattooExisting = true

        viewModel.removeSelectedTattoo()

        #expect(viewModel.tattoos.count == 1)
        #expect(viewModel.isEditingTattoo)
    }

    @Test func unmarkingUnlocksEditing() async throws {
        let viewModel = try await placedViewModel()
        viewModel.isSelectedTattooExisting = true

        viewModel.isSelectedTattooExisting = false
        viewModel.transformTattoo(magnification: 2, rotation: 0)

        let width = try #require(viewModel.selectedTattoo?.placement.width)
        #expect(abs(width - EditorViewModel.defaultTattooWidth * 2) < 1e-5)
    }

    @Test func markingAsExistingStopsGestureInProgress() async throws {
        let viewModel = try await placedViewModel()
        viewModel.opacityEditingChanged(true)

        viewModel.isSelectedTattooExisting = true

        #expect(!viewModel.isInteracting)
    }

    @Test func existingTattooCanStillBeSelected() async throws {
        let viewModel = try await placedViewModel()
        let first = try #require(viewModel.tattoos.first)
        viewModel.isSelectedTattooExisting = true
        viewModel.endEditing()

        viewModel.tapBody(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)

        #expect(viewModel.selectedTattooID == first.id)
        #expect(viewModel.isSelectedTattooExisting)
    }
}
