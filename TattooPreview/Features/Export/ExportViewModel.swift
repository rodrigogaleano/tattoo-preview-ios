import CoreGraphics
import Foundation

/// Opções da imagem para divulgação. Mudar vista ou formato pede uma renderização nova; fundo e @
/// só recompõem a imagem já renderizada.
@Observable
final class ExportViewModel {
    /// O que exige renderizar o avatar de novo.
    struct RenderRequest: Equatable {
        var angle: ExportAngle
        var format: ExportFormat
    }

    let planName: String
    /// Vistas no menu. "Esta tatuagem" só aparece quando a exportação parte de uma tatuagem.
    let angles: [ExportAngle]
    var angle: ExportAngle
    var format: ExportFormat = .stories
    var backgroundStyle: ExportBackgroundStyle = .color
    var color = CGColor(srgbRed: 0.11, green: 0.11, blue: 0.12, alpha: 1)
    var gradientTop = CGColor(srgbRed: 0.24, green: 0.22, blue: 0.27, alpha: 1)
    var gradientBottom = CGColor(srgbRed: 0.05, green: 0.05, blue: 0.06, alpha: 1)
    private(set) var photo: CGImage?
    var handle: String
    var isShowingPhotoError = false

    init(planName: String, tattooID: UUID? = nil, handle: String) {
        self.planName = planName
        self.handle = handle
        if let tattooID {
            angles = [.tattoo(tattooID), .skinTones(tattooID)] + ExportAngle.fixed
            angle = .tattoo(tattooID)
        } else {
            angles = ExportAngle.fixed
            angle = .frontAndBack
        }
    }

    var renderRequest: RenderRequest {
        RenderRequest(angle: angle, format: format)
    }

    /// Foto ainda não escolhida fica na cor, para a prévia não sair vazia.
    var background: ExportBackground {
        switch backgroundStyle {
        case .color: .color(color)
        case .gradient: .gradient(top: gradientTop, bottom: gradientBottom)
        case .photo: photo.map { .photo($0) } ?? .color(color)
        case .transparent: .transparent
        }
    }

    /// O @ como o usuário digitou, sem "@" nem espaços. Vazio é sem marca.
    var normalizedHandle: String {
        handle.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "@"))
    }

    var watermark: String? {
        normalizedHandle.isEmpty ? nil : "@\(normalizedHandle)"
    }

    /// Rótulo de cada foto, na ordem em que saem. Só a grade de tons tem.
    var labels: [String] {
        guard case .skinTones = angle else { return [] }
        return SkinTone.allCases.map { "Tipo \($0.romanNumeral)" }
    }

    var fileName: String {
        "\(planName) - \(angle.name) - \(format.name).png"
    }

    /// Foto de fundo reduzida ao tamanho do quadro: maior que isso só ocupa memória.
    func setPhoto(_ data: Data) {
        do {
            photo = try TattooImageDecoder.decode(data, maxPixelSize: 2_048)
            backgroundStyle = .photo
        } catch {
            isShowingPhotoError = true
        }
    }
}
