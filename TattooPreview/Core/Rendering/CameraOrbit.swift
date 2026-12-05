import Foundation
import simd

/// Câmera girando em volta de um ponto: o centro do avatar (na origem) ou um ponto do corpo em foco.
nonisolated struct CameraOrbit: Equatable {
    static let pitchRange: ClosedRange<Float> = -1.2...1.2
    static let distanceRange: ClosedRange<Float> = 0.5...4.0
    static let defaultDistance: Float = 2.6
    /// Perto o bastante para ver detalhe de mão ou tornozelo, sem atravessar o corpo.
    static let focusDistance: Float = 0.7
    /// Quanto o corpo gira por ponto arrastado na tela.
    static let radiansPerPoint: Float = 0.008

    /// Radianos em volta do eixo vertical; 0 é de frente.
    var yaw: Float = 0
    /// Radianos acima (positivo) ou abaixo do horizonte.
    var pitch: Float = 0
    var distance: Float = defaultDistance
    /// Ponto para onde a câmera olha e em volta do qual gira.
    var target: SIMD3<Float> = .zero

    var position: SIMD3<Float> {
        target + [distance * cos(pitch) * sin(yaw), distance * sin(pitch), distance * cos(pitch) * cos(yaw)]
    }

    /// Aproxima de um ponto do corpo, mantendo o ângulo atual.
    func focused(on point: SIMD3<Float>) -> CameraOrbit {
        var orbit = self
        orbit.target = point
        orbit.distance = Self.focusDistance
        return orbit
    }

    /// Volta ao corpo inteiro, mantendo o ângulo atual.
    func unfocused() -> CameraOrbit {
        var orbit = self
        orbit.target = .zero
        orbit.distance = Self.defaultDistance
        return orbit
    }

    /// O corpo acompanha o dedo: arrastar para a direita gira a frente para a direita,
    /// o que leva a câmera para o lado oposto.
    func dragged(by translation: SIMD2<Float>) -> CameraOrbit {
        var orbit = self
        orbit.yaw -= translation.x * Self.radiansPerPoint
        orbit.pitch = Self.clamp(pitch + translation.y * Self.radiansPerPoint, to: Self.pitchRange)
        return orbit
    }

    /// Pinça abrindo (magnification > 1) aproxima.
    func zoomed(by magnification: Float) -> CameraOrbit {
        guard magnification > 0 else { return self }
        var orbit = self
        orbit.distance = Self.clamp(distance / magnification, to: Self.distanceRange)
        return orbit
    }

    private static func clamp(_ value: Float, to range: ClosedRange<Float>) -> Float {
        min(max(value, range.lowerBound), range.upperBound)
    }
}
