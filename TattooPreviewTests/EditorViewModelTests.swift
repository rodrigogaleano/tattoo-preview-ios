import CoreGraphics
import Foundation
import Testing
@testable import TattooPreview

@MainActor
struct EditorViewModelTests {
    private struct LoadFailure: Error {}

    private func importedViewModel() async throws -> EditorViewModel {
        let viewModel = EditorViewModel()
        let data = try TestImages.png(width: 8, height: 8)
        await viewModel.importTattoo { data }
        return viewModel
    }

    @Test func startsLoading() {
        let viewModel = EditorViewModel()

        #expect(viewModel.avatarState == .loading)
        #expect(viewModel.avatar == AvatarConfiguration())
        #expect(!viewModel.isAdjustingAvatar)
        #expect(viewModel.artwork == nil)
        #expect(!viewModel.isAwaitingPlacement)
    }

    @Test func avatarDidLoadMarksLoaded() {
        let viewModel = EditorViewModel()

        viewModel.avatarDidLoad()

        #expect(viewModel.avatarState == .loaded)
    }

    @Test func avatarDidFailMarksFailed() {
        let viewModel = EditorViewModel()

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
        let viewModel = EditorViewModel()

        await viewModel.importTattoo { Data("not an image".utf8) }

        #expect(viewModel.artwork == nil)
        #expect(viewModel.isShowingImportError)
    }

    @Test func tapWithoutArtworkDoesNotPlace() {
        let viewModel = EditorViewModel()

        viewModel.placeTattoo(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)

        #expect(viewModel.placement == nil)
    }

    @Test func placeTattooUsesDefaultWidthInUVUnits() async throws {
        let viewModel = try await importedViewModel()

        viewModel.placeTattoo(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)

        #expect(viewModel.placement == TattooPlacement(
            uv: [0.3, 0.6],
            size: EditorViewModel.defaultTattooWidth * 0.5,
            rotation: 0,
            opacity: EditorViewModel.defaultTattooOpacity
        ))
        #expect(!viewModel.isAwaitingPlacement)
    }

    @Test func replacingArtworkKeepsPlacement() async throws {
        let viewModel = try await importedViewModel()
        viewModel.placeTattoo(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)
        let placement = viewModel.placement
        let previous = viewModel.artwork

        let data = try TestImages.png(width: 16, height: 8)
        await viewModel.importTattoo { data }

        #expect(viewModel.artwork != previous)
        #expect(viewModel.placement == placement)
    }

    @Test func removeTattooClearsArtworkAndPlacement() async throws {
        let viewModel = try await importedViewModel()
        viewModel.placeTattoo(at: [0.3, 0.6], uvUnitsPerMeter: 0.5)

        viewModel.removeTattoo()

        #expect(viewModel.artwork == nil)
        #expect(viewModel.placement == nil)
    }
}
