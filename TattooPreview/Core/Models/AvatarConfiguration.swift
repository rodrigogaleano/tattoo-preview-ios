import Foundation

nonisolated struct AvatarConfiguration: Equatable, Codable {
    static let weightRange: ClosedRange<Float> = -1...1
    /// Metros.
    static let heightRange: ClosedRange<Float> = 1.40...2.10
    /// Altura do `avatar.usdz`, em metros. As medidas em cm partem dela.
    static let modelHeight: Float = 1.73

    /// −1 magro, 1 corpulento.
    var weight: Float = 0
    var skinTone: SkinTone = .typeIII
    /// Altura da pessoa em metros. Sem nada na cena para comparar, mudar a altura não muda o que se vê:
    /// só a conversão para cm (o corpo inteiro escala por igual, sem mudar as proporções).
    var height: Float = Self.modelHeight

    /// Quanto 1 metro do modelo vale no corpo da pessoa.
    var bodyScale: Float {
        height / Self.modelHeight
    }

    init(weight: Float = 0, skinTone: SkinTone = .typeIII, height: Float = Self.modelHeight) {
        self.weight = weight
        self.skinTone = skinTone
        self.height = height
    }

    private enum CodingKeys: String, CodingKey {
        case weight, skinTone, height
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        weight = try container.decode(Float.self, forKey: .weight)
        skinTone = try container.decode(SkinTone.self, forKey: .skinTone)
        height = try container.decodeIfPresent(Float.self, forKey: .height) ?? Self.modelHeight
    }
}
