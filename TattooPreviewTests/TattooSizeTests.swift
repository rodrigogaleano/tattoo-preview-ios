import CoreGraphics
import Foundation
import Testing
@testable import TattooPreview

@MainActor
struct TattooSizeTests {
    /// Arte 2:1 posicionada com a largura padrão (8 cm no modelo).
    private func placedViewModel() async throws -> EditorViewModel {
        let viewModel = EditorViewModel(store: InMemoryEditorStore(), backgroundRemover: KeepBackground())
        let data = try TestImages.png(width: 20, height: 10)
        await viewModel.importAndPick { data }
        viewModel.tapBody(at: [0.5, 0.5], uvUnitsPerMeter: 0.5)
        return viewModel
    }

    private func expectSize(_ size: SIMD2<Float>?, _ expected: SIMD2<Float>) {
        guard let size else {
            Issue.record("Sem tamanho")
            return
        }
        #expect(abs(size.x - expected.x) < 0.01)
        #expect(abs(size.y - expected.y) < 0.01)
    }

    @Test func sizeFollowsArtworkAspect() async throws {
        let viewModel = try await placedViewModel()

        expectSize(viewModel.selectedTattooSize, [8, 4])
    }

    @Test func noSizeWithoutSelection() async throws {
        let viewModel = try await placedViewModel()

        viewModel.endEditing()

        #expect(viewModel.selectedTattooSize == nil)
    }

    @Test func tallerBodyMeasuresLargerWithoutMovingTheTattoo() async throws {
        let viewModel = try await placedViewModel()
        let uvSize = viewModel.selectedTattoo?.uvSize

        viewModel.avatar.height = AvatarConfiguration.modelHeight * 1.25

        expectSize(viewModel.selectedTattooSize, [10, 5])
        #expect(viewModel.selectedTattoo?.uvSize == uvSize)
    }

    @Test func settingWidthAccountsForHeight() async throws {
        let viewModel = try await placedViewModel()
        viewModel.avatar.height = AvatarConfiguration.modelHeight * 1.25

        viewModel.setSelectedTattooWidth(centimeters: 15)

        expectSize(viewModel.selectedTattooSize, [15, 7.5])
        #expect(abs((viewModel.selectedTattoo?.placement.width ?? 0) - 0.12) < 1e-5)
    }

    @Test func settingWidthIsClampedToRange() async throws {
        let viewModel = try await placedViewModel()

        viewModel.setSelectedTattooWidth(centimeters: 500)

        #expect(viewModel.selectedTattoo?.placement.width == TattooPlacement.widthRange.upperBound)
    }

    @Test func settingWidthIgnoresNonPositiveValues() async throws {
        let viewModel = try await placedViewModel()

        viewModel.setSelectedTattooWidth(centimeters: 0)

        expectSize(viewModel.selectedTattooSize, [8, 4])
    }

    @Test func settingWidthDoesNotChangeExistingTattoo() async throws {
        let viewModel = try await placedViewModel()
        viewModel.isSelectedTattooExisting = true

        viewModel.setSelectedTattooWidth(centimeters: 20)

        expectSize(viewModel.selectedTattooSize, [8, 4])
    }

    @Test func parsesCommaOrDot() {
        #expect(TattooEditingPanel.parseCentimeters("12,5") == 12.5)
        #expect(TattooEditingPanel.parseCentimeters(" 9.5 ") == 9.5)
        #expect(TattooEditingPanel.parseCentimeters("abc") == nil)
    }
}
