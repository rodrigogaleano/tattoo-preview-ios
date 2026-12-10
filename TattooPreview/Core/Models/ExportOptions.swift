import CoreGraphics
import Foundation

/// De onde a câmera vê o corpo na imagem exportada. Lados e membros são os da pessoa,
/// não os da tela: o braço direito dela aparece à esquerda na vista de frente.
nonisolated enum ExportAngle: Hashable {
    case current
    case front
    case back
    case frontAndBack
    case rightSide
    case leftSide
    case chest
    case rightArm
    case leftArm
    case rightLeg
    case leftLeg
    case tattoo(UUID)

    /// Vistas que não dependem de uma tatuagem, na ordem do menu.
    static let fixed: [ExportAngle] = [
        .current, .front, .back, .frontAndBack, .rightSide, .leftSide,
        .chest, .rightArm, .leftArm, .rightLeg, .leftLeg
    ]

    var name: String {
        switch self {
        case .current: "Vista atual"
        case .front: "Frente"
        case .back: "Costas"
        case .frontAndBack: "Frente e costas"
        case .rightSide: "Lado direito"
        case .leftSide: "Lado esquerdo"
        case .chest: "Peito"
        case .rightArm: "Braço direito"
        case .leftArm: "Braço esquerdo"
        case .rightLeg: "Perna direita"
        case .leftLeg: "Perna esquerda"
        case .tattoo: "Esta tatuagem"
        }
    }
}

nonisolated enum ExportFormat: CaseIterable, Hashable {
    case stories
    case feed
    case square

    var name: String {
        switch self {
        case .stories: "Stories"
        case .feed: "Feed"
        case .square: "Quadrado"
        }
    }

    /// Pixels nos tamanhos que o Instagram usa: 9:16, 4:5 e 1:1.
    var pixelSize: (width: Int, height: Int) {
        switch self {
        case .stories: (1_080, 1_920)
        case .feed: (1_080, 1_350)
        case .square: (1_080, 1_080)
        }
    }
}

nonisolated enum ExportBackgroundStyle: CaseIterable, Hashable {
    case color
    case gradient
    case photo
    case transparent

    var name: String {
        switch self {
        case .color: "Cor"
        case .gradient: "Degradê"
        case .photo: "Foto"
        case .transparent: "Sem fundo"
        }
    }
}

/// Fundo pronto para desenhar. Foto sem imagem escolhida cai na cor.
nonisolated enum ExportBackground: Equatable {
    case color(CGColor)
    case gradient(top: CGColor, bottom: CGColor)
    case photo(CGImage)
    case transparent
}
