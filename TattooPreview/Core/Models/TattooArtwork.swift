import CoreGraphics
import Foundation

/// Arte importada pelo usuário. Cada importação decodifica uma `CGImage` nova,
/// então a igualdade é por identidade da imagem, sem comparar pixels.
nonisolated struct TattooArtwork: Equatable {
    let image: CGImage

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.image === rhs.image
    }
}
