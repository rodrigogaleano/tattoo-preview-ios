import CoreGraphics
import Foundation
import Testing
@testable import TattooPreview

@MainActor
struct ExportViewModelTests {
    @Test func fromThePlanStartsWithFrontAndBack() {
        let viewModel = ExportViewModel(planName: "Plano A", handle: "")

        #expect(viewModel.angle == .frontAndBack)
        #expect(viewModel.angles == ExportAngle.fixed)
        #expect(viewModel.format == .stories)
    }

    @Test func fromATattooStartsFocusedOnIt() {
        let id = UUID()

        let viewModel = ExportViewModel(planName: "Plano A", tattooID: id, handle: "")

        #expect(viewModel.angle == .tattoo(id))
        #expect(viewModel.angles.prefix(2) == [.tattoo(id), .skinTones(id)])
        #expect(viewModel.labels.isEmpty)
    }

    @Test func skinToneGridLabelsEachTone() {
        let id = UUID()
        let viewModel = ExportViewModel(planName: "Plano A", tattooID: id, handle: "")

        viewModel.angle = .skinTones(id)

        #expect(viewModel.labels == ["Tipo I", "Tipo II", "Tipo III", "Tipo IV", "Tipo V", "Tipo VI"])
    }

    @Test func handleIsNormalized() {
        let viewModel = ExportViewModel(planName: "Plano A", handle: "  @estudio.tinta ")

        #expect(viewModel.normalizedHandle == "estudio.tinta")
        #expect(viewModel.watermark == "@estudio.tinta")
    }

    @Test func emptyHandleHasNoWatermark() {
        #expect(ExportViewModel(planName: "Plano A", handle: " @ ").watermark == nil)
    }

    @Test func photoWithoutImageFallsBackToColor() {
        let viewModel = ExportViewModel(planName: "Plano A", handle: "")

        viewModel.backgroundStyle = .photo

        #expect(viewModel.background == .color(viewModel.color))
    }

    @Test func choosingAPhotoSwitchesToIt() throws {
        let viewModel = ExportViewModel(planName: "Plano A", handle: "")

        viewModel.setPhoto(try TestImages.png(width: 30, height: 20))

        #expect(viewModel.backgroundStyle == .photo)
        #expect(viewModel.photo?.width == 30)
    }

    @Test func unreadablePhotoShowsError() {
        let viewModel = ExportViewModel(planName: "Plano A", handle: "")

        viewModel.setPhoto(Data("não é imagem".utf8))

        #expect(viewModel.isShowingPhotoError)
        #expect(viewModel.backgroundStyle == .color)
    }

    @Test func backgroundChangesDoNotAskForANewRender() {
        let viewModel = ExportViewModel(planName: "Plano A", handle: "")
        let request = viewModel.renderRequest

        viewModel.backgroundStyle = .gradient
        viewModel.handle = "estudio"

        #expect(viewModel.renderRequest == request)
    }

    @Test func fileNameNamesPlanViewAndFormat() {
        let viewModel = ExportViewModel(planName: "Plano A", handle: "")
        viewModel.angle = .rightArm
        viewModel.format = .feed

        #expect(viewModel.fileName == "Plano A - Braço direito - Feed.png")
    }
}
