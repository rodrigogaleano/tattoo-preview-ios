import CoreGraphics
import Testing
@testable import TattooPreview

@MainActor
struct TattooExtractionViewModelTests {
    private func viewModel(ink: CGColor? = CGColor(gray: 0.08, alpha: 1)) throws -> TattooExtractionViewModel {
        let viewModel = TattooExtractionViewModel(photo: try TattooInkExtractorTests().skinPhoto(ink: ink))
        viewModel.quad = .inset(by: 0)
        return viewModel
    }

    @Test func startsFramingWithoutAResult() throws {
        let viewModel = try viewModel()

        #expect(viewModel.step == .framing)
        #expect(viewModel.result == nil)
        #expect(!viewModel.foundNoInk)
    }

    @Test func confirmingTheFramingExtractsTheInk() async throws {
        let viewModel = try viewModel()

        await viewModel.confirmFraming()

        #expect(viewModel.step == .adjusting)
        #expect(viewModel.result != nil)
        #expect(!viewModel.isProcessing)
    }

    @Test func plainSkinReportsNoInk() async throws {
        let viewModel = try viewModel(ink: nil)

        await viewModel.confirmFraming()

        #expect(viewModel.foundNoInk)
    }

    @Test func goingBackDropsTheResult() async throws {
        let viewModel = try viewModel()
        await viewModel.confirmFraming()

        viewModel.backToFraming()

        #expect(viewModel.step == .framing)
        #expect(viewModel.result == nil)
    }
}
