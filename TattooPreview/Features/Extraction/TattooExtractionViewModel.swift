import CoreGraphics
import Foundation

/// Extrai a tatuagem de uma foto de referência em dois passos: enquadrar (os quatro cantos, que
/// também corrigem a perspectiva) e ajustar a limpeza do resultado.
@Observable
final class TattooExtractionViewModel {
    enum Step {
        case framing
        case adjusting
    }

    let photo: CGImage
    private(set) var step = Step.framing
    var quad = TattooInkExtractor.Quad.inset(by: 0.2)
    var settings = TattooInkExtractor.Settings()
    private(set) var result: CGImage?
    private(set) var isProcessing = false
    private var straightened: CGImage?

    init(photo: CGImage) {
        self.photo = photo
    }

    /// Terminou de extrair e não sobrou tinta: enquadramento ou limpeza errados.
    var foundNoInk: Bool {
        step == .adjusting && !isProcessing && result == nil
    }

    func confirmFraming() async {
        step = .adjusting
        result = nil
        isProcessing = true
        straightened = await Self.straighten(photo, quad: quad)
        await extract()
    }

    func backToFraming() {
        step = .framing
        result = nil
        straightened = nil
    }

    /// Roda de novo com os ajustes atuais. Chamadas sobrepostas ficam só com a mais recente.
    func extract() async {
        guard let straightened else {
            isProcessing = false
            return
        }
        isProcessing = true
        let settings = settings
        let extracted = await Self.extract(straightened, settings: settings)
        guard settings == self.settings, step == .adjusting else { return }
        result = extracted
        isProcessing = false
    }

    @concurrent
    private static func straighten(_ photo: CGImage, quad: TattooInkExtractor.Quad) async -> CGImage? {
        TattooInkExtractor.straighten(photo, to: quad, maxPixelSize: TattooImageDecoder.maxPixelSize)
    }

    @concurrent
    private static func extract(_ image: CGImage, settings: TattooInkExtractor.Settings) async -> CGImage? {
        TattooInkExtractor.extract(from: image, settings: settings)
    }
}
