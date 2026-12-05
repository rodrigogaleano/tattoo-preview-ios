import CoreGraphics
import Foundation
import Testing
@testable import TattooPreview

@MainActor
struct EditorViewModelTests {
    private struct LoadFailure: Error {}

    private func importedViewModel() async throws -> EditorViewModel {
        let viewModel = EditorViewModel(store: InMemoryEditorStore())
        let data = try TestImages.png(width: 8, height: 8)
        await viewModel.importTattoo { data }
        return viewModel
    }

    private func placedViewModel() async throws -> EditorViewModel {
        let viewModel = try await importedViewModel()
        viewModel.placeTattoo(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)
        return viewModel
    }

    @Test func startsLoading() {
        let viewModel = EditorViewModel(store: InMemoryEditorStore())

        #expect(viewModel.avatarState == .loading)
        #expect(viewModel.avatar == AvatarConfiguration())
        #expect(!viewModel.isAdjustingAvatar)
        #expect(viewModel.artwork == nil)
        #expect(!viewModel.isAwaitingPlacement)
    }

    @Test func avatarDidLoadMarksLoaded() {
        let viewModel = EditorViewModel(store: InMemoryEditorStore())

        viewModel.avatarDidLoad()

        #expect(viewModel.avatarState == .loaded)
    }

    @Test func avatarDidFailMarksFailed() {
        let viewModel = EditorViewModel(store: InMemoryEditorStore())

        viewModel.avatarDidFail()

        #expect(viewModel.avatarState == .failed)
    }

    @Test func importingArtworkAwaitsPlacement() async throws {
        let viewModel = try await importedViewModel()

        #expect(viewModel.artwork?.image.width == 8)
        #expect(viewModel.isAwaitingPlacement)
        #expect(!viewModel.isShowingImportError)
    }

    @Test func failedLoadKeepsPreviousArtworkAndShowsError() async throws {
        let viewModel = try await importedViewModel()
        let previous = viewModel.artwork

        await viewModel.importTattoo { throw LoadFailure() }

        #expect(viewModel.artwork == previous)
        #expect(viewModel.isShowingImportError)
    }

    @Test func unreadableDataShowsError() async {
        let viewModel = EditorViewModel(store: InMemoryEditorStore())

        await viewModel.importTattoo { Data("not an image".utf8) }

        #expect(viewModel.artwork == nil)
        #expect(viewModel.isShowingImportError)
    }

    @Test func tapWithoutArtworkDoesNotPlace() {
        let viewModel = EditorViewModel(store: InMemoryEditorStore())

        viewModel.placeTattoo(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)

        #expect(viewModel.placement == nil)
    }

    @Test func placingUsesDefaultsAndStartsEditing() async throws {
        let viewModel = try await importedViewModel()

        viewModel.placeTattoo(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)

        #expect(viewModel.placement == TattooPlacement(
            uv: [0.3, 0.6],
            uvUnitsPerMeter: 0.5,
            width: EditorViewModel.defaultTattooWidth,
            rotation: 0,
            opacity: EditorViewModel.defaultTattooOpacity
        ))
        #expect(!viewModel.isAwaitingPlacement)
        #expect(viewModel.isEditingTattoo)
    }

    @Test func tapOutsideEditingDoesNotMoveTattoo() async throws {
        let viewModel = try await placedViewModel()
        viewModel.endEditing()

        viewModel.placeTattoo(at: [0.9, 0.9], uvUnitsPerMeter: 1)

        #expect(viewModel.placement?.uv == [0.3, 0.6])
        #expect(!viewModel.canPlaceByTap)
    }

    @Test func dragKeepsOffsetBetweenFingerAndCenter() async throws {
        let viewModel = try await placedViewModel()

        // A primeira amostra processada já chega longe do toque inicial.
        viewModel.dragTattoo(from: [0.32, 0.6], to: [0.37, 0.65], uvUnitsPerMeter: 0.6)

        var placement = try #require(viewModel.placement)
        #expect(abs(placement.uv.x - 0.35) < 1e-5)
        #expect(abs(placement.uv.y - 0.65) < 1e-5)
        #expect(viewModel.isDraggingTattoo)

        viewModel.dragTattoo(from: nil, to: [0.42, 0.7], uvUnitsPerMeter: 0.8)

        placement = try #require(viewModel.placement)
        #expect(abs(placement.uv.x - 0.4) < 1e-5)
        #expect(abs(placement.uv.y - 0.7) < 1e-5)
        #expect(placement.uvUnitsPerMeter == 0.8)
        #expect(placement.width == EditorViewModel.defaultTattooWidth)
        #expect(viewModel.isInteracting)

        viewModel.endDrag()

        #expect(!viewModel.isInteracting)
    }

    @Test func dragOutsideEditingIsIgnored() async throws {
        let viewModel = try await placedViewModel()
        viewModel.endEditing()

        viewModel.dragTattoo(from: [0.3, 0.6], to: [0.5, 0.5], uvUnitsPerMeter: 0.5)

        #expect(viewModel.placement?.uv == [0.3, 0.6])
        #expect(!viewModel.isInteracting)
    }

    @Test func dragStartingOffTheBodyIsIgnored() async throws {
        let viewModel = try await placedViewModel()

        viewModel.dragTattoo(from: nil, to: [0.5, 0.5], uvUnitsPerMeter: 0.5)

        #expect(viewModel.placement?.uv == [0.3, 0.6])
        #expect(!viewModel.isDraggingTattoo)
    }

    @Test func transformScalesAndRotatesFromGestureStart() async throws {
        let viewModel = try await placedViewModel()

        viewModel.transformTattoo(magnification: 1.5, rotation: 0.2)
        viewModel.transformTattoo(magnification: 2, rotation: 0.5)

        let placement = try #require(viewModel.placement)
        #expect(abs(placement.width - EditorViewModel.defaultTattooWidth * 2) < 1e-5)
        #expect(abs(placement.rotation - -0.5) < 1e-5)
        #expect(viewModel.isInteracting)

        viewModel.endTransform()
        viewModel.transformTattoo(magnification: 0.5, rotation: 0)

        #expect(abs((viewModel.placement?.width ?? 0) - EditorViewModel.defaultTattooWidth) < 1e-5)
    }

    @Test func widthIsClamped() async throws {
        let viewModel = try await placedViewModel()

        viewModel.transformTattoo(magnification: 100, rotation: 0)
        #expect(viewModel.placement?.width == TattooPlacement.widthRange.upperBound)

        viewModel.transformTattoo(magnification: 0.001, rotation: 0)
        #expect(viewModel.placement?.width == TattooPlacement.widthRange.lowerBound)
    }

    @Test func opacityIsClampedAndMarksInteraction() async throws {
        let viewModel = try await placedViewModel()

        viewModel.opacityEditingChanged(true)
        viewModel.tattooOpacity = 0

        #expect(viewModel.placement?.opacity == TattooPlacement.opacityRange.lowerBound)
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

    @Test func replacingArtworkKeepsPlacement() async throws {
        let viewModel = try await placedViewModel()
        let placement = viewModel.placement
        let previous = viewModel.artwork

        let data = try TestImages.png(width: 16, height: 8)
        await viewModel.importTattoo { data }

        #expect(viewModel.artwork != previous)
        #expect(viewModel.placement == placement)
    }

    @Test func removeTattooClearsEverything() async throws {
        let viewModel = try await placedViewModel()

        viewModel.removeTattoo()

        #expect(viewModel.artwork == nil)
        #expect(viewModel.placement == nil)
        #expect(!viewModel.isEditingTattoo)
    }
}
