import Foundation

nonisolated struct TattooPlacement: Equatable, Codable {
    static let widthRange: ClosedRange<Float> = 0.02...0.40
    static let opacityRange: ClosedRange<Float> = 0.2...1

    /// Origem embaixo à esquerda (convenção USD).
    var uv: SIMD2<Float>
    /// Densidade de UV no ponto do corpo onde a tatuagem está, para converter a largura física.
    var uvUnitsPerMeter: Float
    /// Largura física em metros: mantém o tamanho ao mover entre regiões com densidades de UV diferentes.
    var width: Float
    /// Radianos, anti-horário no espaço de UV.
    var rotation: Float
    var opacity: Float

    /// Largura em unidades de UV, que é o que o compositor desenha.
    var uvWidth: Float {
        width * uvUnitsPerMeter
    }
}
