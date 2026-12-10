import CoreGraphics
import Foundation
import simd

/// Uma tatuagem posicionada no corpo.
nonisolated struct Tattoo: Identifiable, Equatable {
    let id: UUID
    var artwork: TattooArtwork
    var placement: TattooPlacement
    /// Tatuagem que o usuário já tem no corpo: fica travada e não pode ser editada nem removida.
    var isExisting: Bool
    /// Plano da tatuagem nova. A que o usuário já tem não pertence a plano: aparece em todos.
    var planID: UUID?

    init(
        id: UUID = UUID(),
        artwork: TattooArtwork,
        placement: TattooPlacement,
        isExisting: Bool = false,
        planID: UUID? = nil
    ) {
        self.id = id
        self.artwork = artwork
        self.placement = placement
        self.isExisting = isExisting
        self.planID = planID
    }

    /// Tamanho em UV, com a proporção da arte.
    var uvSize: SIMD2<Float> {
        let width = placement.uvWidth
        return [width, width * Float(artwork.image.height) / Float(artwork.image.width)]
    }

    /// Largura × altura em cm num corpo `bodyScale` vezes o do modelo.
    func sizeInCentimeters(bodyScale: Float) -> SIMD2<Float> {
        let width = placement.width * bodyScale * 100
        return [width, width * Float(artwork.image.height) / Float(artwork.image.width)]
    }

    /// Se o ponto cai dentro do retângulo (girado) da arte. Usa o retângulo inteiro, não o traço,
    /// para que tocar numa área transparente da arte ainda a selecione.
    func contains(_ uv: SIMD2<Float>) -> Bool {
        let offset = uv - placement.uv
        let angle = -placement.rotation
        let local = SIMD2(
            offset.x * cos(angle) - offset.y * sin(angle),
            offset.x * sin(angle) + offset.y * cos(angle)
        )
        let half = uvSize / 2
        return abs(local.x) <= half.x && abs(local.y) <= half.y
    }
}
