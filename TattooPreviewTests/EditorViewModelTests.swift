import CoreGraphics
import Foundation
import Testing
@testable import TattooPreview

@MainActor
struct EditorViewModelTests {
    private struct LoadFailure: Error {}

    private func makeViewModel() -> EditorViewModel {
        EditorViewModel(store: InMemoryEditorStore(), backgroundRemover: KeepBackground())
    }

    private func importArtwork(into viewModel: EditorViewModel, width: Int = 8, height: Int = 8) async throws {
        let data = try TestImages.png(width: width, height: height)
        await viewModel.importAndPick { data }
    }

    /// Com densidade 0,5 e largura padrão, a arte quadrada ocupa ±0,02 em UV ao redor do centro.
    private func addTattoo(to viewModel: EditorViewModel, at uv: SIMD2<Float>) async throws {
        try await importArtwork(into: viewModel)
        viewModel.tapBody(at: uv, uvUnitsPerMeter: 0.5)
    }

    private func placedViewModel() async throws -> EditorViewModel {
        let viewModel = makeViewModel()
        try await addTattoo(to: viewModel, at: [0.3, 0.6])
        return viewModel
    }

    @Test func startsLoadingWithoutTattoos() {
        let viewModel = makeViewModel()

        #expect(viewModel.avatarState == .loading)
        #expect(viewModel.avatar == AvatarConfiguration())
        #expect(!viewModel.isAdjustingAvatar)
        #expect(viewModel.tattoos.isEmpty)
        #expect(!viewModel.isAwaitingPlacement)
        #expect(!viewModel.isEditingTattoo)
    }

    @Test func avatarDidLoadMarksLoaded() {
        let viewModel = makeViewModel()

        viewModel.avatarDidLoad()

        #expect(viewModel.avatarState == .loaded)
    }

    @Test func avatarDidFailMarksFailed() {
        let viewModel = makeViewModel()

        viewModel.avatarDidFail()

        #expect(viewModel.avatarState == .failed)
    }

    @Test func importingArtworkAwaitsPlacement() async throws {
        let viewModel = makeViewModel()

        try await importArtwork(into: viewModel)

        #expect(viewModel.pendingArtwork?.image.width == 8)
        #expect(viewModel.isAwaitingPlacement)
        #expect(viewModel.tattoos.isEmpty)
        #expect(!viewModel.isShowingImportError)
    }

    @Test func failedLoadShowsErrorAndKeepsTattoos() async throws {
        let viewModel = try await placedViewModel()

        await viewModel.importAndPick { throw LoadFailure() }

        #expect(viewModel.tattoos.count == 1)
        #expect(!viewModel.isAwaitingPlacement)
        #expect(viewModel.isShowingImportError)
    }

    @Test func unreadableDataShowsError() async {
        let viewModel = makeViewModel()

        await viewModel.importAndPick { Data("not an image".utf8) }

        #expect(!viewModel.isAwaitingPlacement)
        #expect(viewModel.isShowingImportError)
    }

    @Test func cancelingDropsPendingArtwork() async throws {
        let viewModel = makeViewModel()
        try await importArtwork(into: viewModel)

        viewModel.cancelPendingTattoo()

        #expect(!viewModel.isAwaitingPlacement)
        #expect(viewModel.tattoos.isEmpty)
    }

    @Test func tapWithoutArtworkOrTattoosDoesNothing() {
        let viewModel = makeViewModel()

        viewModel.tapBody(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)

        #expect(viewModel.tattoos.isEmpty)
        #expect(!viewModel.isEditingTattoo)
    }

    @Test func placingAddsTattooWithDefaultsAndSelectsIt() async throws {
        let viewModel = try await placedViewModel()

        let tattoo = try #require(viewModel.tattoos.first)
        #expect(tattoo.placement == TattooPlacement(
            uv: [0.3, 0.6],
            uvUnitsPerMeter: 0.5,
            width: EditorViewModel.defaultTattooWidth,
            rotation: 0,
            opacity: EditorViewModel.defaultTattooOpacity
        ))
        #expect(viewModel.selectedTattooID == tattoo.id)
        #expect(!viewModel.isAwaitingPlacement)
    }

    @Test func addingAnotherTattooKeepsTheFirst() async throws {
        let viewModel = try await placedViewModel()
        let first = try #require(viewModel.tattoos.first)

        try await addTattoo(to: viewModel, at: [0.7, 0.2])

        #expect(viewModel.tattoos.count == 2)
        #expect(viewModel.tattoos.first == first)
        #expect(viewModel.selectedTattoo?.placement.uv == [0.7, 0.2])
    }

    @Test func importingWhileEditingEndsEditing() async throws {
        let viewModel = try await placedViewModel()

        try await importArtwork(into: viewModel)

        #expect(!viewModel.isEditingTattoo)
        #expect(viewModel.isAwaitingPlacement)
    }

    @Test func tappingATattooSelectsIt() async throws {
        let viewModel = try await placedViewModel()
        let first = try #require(viewModel.tattoos.first)
        try await addTattoo(to: viewModel, at: [0.7, 0.2])

        viewModel.tapBody(at: [0.31, 0.59], uvUnitsPerMeter: 0.5)

        #expect(viewModel.selectedTattooID == first.id)
        #expect(viewModel.tattoos.first?.placement == first.placement)
    }

    @Test func tappingOverlapSelectsTheTopTattoo() async throws {
        let viewModel = try await placedViewModel()
        try await addTattoo(to: viewModel, at: [0.31, 0.6])
        let top = try #require(viewModel.tattoos.last)
        viewModel.endEditing()

        viewModel.tapBody(at: [0.305, 0.6], uvUnitsPerMeter: 0.5)

        #expect(viewModel.selectedTattooID == top.id)
    }

    @Test func tappingEmptySkinEndsEditing() async throws {
        let viewModel = try await placedViewModel()

        viewModel.tapBody(at: [0.9, 0.9], uvUnitsPerMeter: 1)

        #expect(!viewModel.isEditingTattoo)
        #expect(viewModel.tattoos.first?.placement.uv == [0.3, 0.6])
    }

    @Test func tappingOutsideTheBodyEndsEditing() async throws {
        let viewModel = try await placedViewModel()

        viewModel.tapOutsideBody()

        #expect(!viewModel.isEditingTattoo)
    }

    @Test func dragKeepsOffsetBetweenFingerAndCenter() async throws {
        let viewModel = try await placedViewModel()

        // A primeira amostra processada já chega longe do toque inicial.
        viewModel.dragTattoo(from: [0.32, 0.6], to: [0.37, 0.65], uvUnitsPerMeter: 0.6)

        var placement = try #require(viewModel.selectedTattoo?.placement)
        #expect(abs(placement.uv.x - 0.35) < 1e-5)
        #expect(abs(placement.uv.y - 0.65) < 1e-5)
        #expect(viewModel.isDraggingTattoo)

        viewModel.dragTattoo(from: nil, to: [0.42, 0.7], uvUnitsPerMeter: 0.8)

        placement = try #require(viewModel.selectedTattoo?.placement)
        #expect(abs(placement.uv.x - 0.4) < 1e-5)
        #expect(abs(placement.uv.y - 0.7) < 1e-5)
        #expect(placement.uvUnitsPerMeter == 0.8)
        #expect(placement.width == EditorViewModel.defaultTattooWidth)
        #expect(viewModel.isInteracting)

        viewModel.endDrag()

        #expect(!viewModel.isInteracting)
    }

    @Test func dragMovesOnlyTheSelectedTattoo() async throws {
        let viewModel = try await placedViewModel()
        let first = try #require(viewModel.tattoos.first)
        try await addTattoo(to: viewModel, at: [0.7, 0.2])

        viewModel.dragTattoo(from: [0.7, 0.2], to: [0.75, 0.25], uvUnitsPerMeter: 0.5)

        #expect(viewModel.tattoos.first == first)
        #expect(viewModel.tattoos.last?.placement.uv == [0.75, 0.25])
    }

    @Test func dragWithoutSelectionIsIgnored() async throws {
        let viewModel = try await placedViewModel()
        viewModel.endEditing()

        viewModel.dragTattoo(from: [0.3, 0.6], to: [0.5, 0.5], uvUnitsPerMeter: 0.5)

        #expect(viewModel.tattoos.first?.placement.uv == [0.3, 0.6])
        #expect(!viewModel.isInteracting)
    }

    @Test func dragStartingOffTheBodyIsIgnored() async throws {
        let viewModel = try await placedViewModel()

        viewModel.dragTattoo(from: nil, to: [0.5, 0.5], uvUnitsPerMeter: 0.5)

        #expect(viewModel.selectedTattoo?.placement.uv == [0.3, 0.6])
        #expect(!viewModel.isDraggingTattoo)
    }

    @Test func transformScalesAndRotatesFromGestureStart() async throws {
        let viewModel = try await placedViewModel()

        viewModel.transformTattoo(magnification: 1.5, rotation: 0.2)
        viewModel.transformTattoo(magnification: 2, rotation: 0.5)

        let placement = try #require(viewModel.selectedTattoo?.placement)
        #expect(abs(placement.width - EditorViewModel.defaultTattooWidth * 2) < 1e-5)
        #expect(abs(placement.rotation - -0.5) < 1e-5)
        #expect(viewModel.isInteracting)

        viewModel.endTransform()
        viewModel.transformTattoo(magnification: 0.5, rotation: 0)

        #expect(abs((viewModel.selectedTattoo?.placement.width ?? 0) - EditorViewModel.defaultTattooWidth) < 1e-5)
    }

    @Test func widthIsClamped() async throws {
        let viewModel = try await placedViewModel()

        viewModel.transformTattoo(magnification: 100, rotation: 0)
        #expect(viewModel.selectedTattoo?.placement.width == TattooPlacement.widthRange.upperBound)

        viewModel.transformTattoo(magnification: 0.001, rotation: 0)
        #expect(viewModel.selectedTattoo?.placement.width == TattooPlacement.widthRange.lowerBound)
    }

    @Test func opacityIsClampedAndMarksInteraction() async throws {
        let viewModel = try await placedViewModel()

        viewModel.opacityEditingChanged(true)
        viewModel.tattooOpacity = 0

        #expect(viewModel.selectedTattoo?.placement.opacity == TattooPlacement.opacityRange.lowerBound)
        #expect(viewModel.isInteracting)

        viewModel.opacityEditingChanged(false)

        #expect(!viewModel.isInteracting)
    }

    @Test func endEditingStopsGestures() async throws {
        let viewModel = try await placedViewModel()
        viewModel.transformTattoo(magnification: 2, rotation: 0)

        viewModel.endEditing()

        #expect(!viewModel.isEditingTattoo)
        #expect(!viewModel.isInteracting)
    }

    @Test func removingDeletesOnlyTheSelectedTattoo() async throws {
        let viewModel = try await placedViewModel()
        let first = try #require(viewModel.tattoos.first)
        try await addTattoo(to: viewModel, at: [0.7, 0.2])

        viewModel.removeSelectedTattoo()

        #expect(viewModel.tattoos == [first])
        #expect(!viewModel.isEditingTattoo)
    }
}
