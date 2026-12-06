import CoreGraphics

/// Tira o fundo de uma arte importada. Quando não há o que tirar, devolve a própria imagem.
protocol ArtworkBackgroundRemover: Sendable {
    func removingBackground(from image: CGImage) async -> CGImage
}
