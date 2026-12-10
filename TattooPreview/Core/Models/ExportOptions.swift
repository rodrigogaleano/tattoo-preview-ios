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
    /// A mesma foto de "Esta tatuagem" nos seis tons de pele, em grade.
    case skinTones(UUID)

    /// Vistas que não dependem de uma tatuagem, na ordem do menu.
    static let fixed: [ExportAngle] = [
        .current, .front, .back, .frontAndBack, .rightSide, .leftSide,
        .chest, .rightArm, .leftArm, .rightLeg, .leftLeg
    ]

    /// A tatuagem que a vista enquadra, quando enquadra uma.
    var tattooID: UUID? {
        switch self {
        case .tattoo(let id), .skinTones(let id): id
        default: nil
        }
    }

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
        case .skinTones: "Nos 6 tons de pele"
        }
    }
}

/// Como as fotos se dividem no quadro: até três lado a lado; mais que isso, em grade de duas
/// colunas nos formatos em pé e de três no quadrado.
nonisolated struct ExportLayout: Equatable {
    var columns: Int
    var rows: Int

    init(columns: Int, rows: Int) {
        self.columns = columns
        self.rows = rows
    }

    init(count: Int, format: ExportFormat) {
        let count = max(count, 1)
        columns = count <= 3 ? count : (format == .square ? 3 : 2)
        rows = (count + columns - 1) / columns
    }

    /// Tamanho em pixels de cada célula no formato.
    func cellSize(in format: ExportFormat) -> (width: Int, height: Int) {
        (format.pixelSize.width / columns, format.pixelSize.height / rows)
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
