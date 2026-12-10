import Foundation
import simd

/// Uma foto da exportação: o ângulo da câmera e quanto do corpo precisa caber.
nonisolated struct ExportShot: Equatable {
    enum Framing: Equatable {
        /// O corpo inteiro cabe, com folga, seja qual for o formato.
        case wholeBody
        /// Uma caixa de largura × altura em metros, de frente para a câmera, que precisa caber inteira.
        /// Num formato alto (Stories) a perna ocupa a altura; num quadrado, o que for mais justo.
        case box(width: Float, height: Float)
    }

    /// Ângulo e alvo. A distância vem do enquadramento.
    var orbit: CameraOrbit
    var framing: Framing
    /// Tom de pele só desta foto. Nil mantém o do avatar.
    var skinTone: SkinTone?
}

/// Converte uma vista escolhida em fotos. Sem regiões (avatar não carregado) ou sem a tatuagem
/// encontrada no corpo, cai na frente inteira.
nonisolated enum ExportFraming {
    /// Ângulo de visão vertical da câmera da exportação, mais fechado que o da tela para deformar menos.
    static let fieldOfView: Float = 40 * .pi / 180
    /// Mesma conta do campo de visão da tela, para "Vista atual" sair parecida com o que o usuário vê.
    static let screenFieldOfView: Float = 60 * .pi / 180
    /// Proporção de um iPhone em retrato, para "Vista atual" pegar a largura que aparecia na tela.
    static let screenAspect: Float = 0.46

    static func shots(
        for angle: ExportAngle,
        regions: BodyRegions?,
        current: CameraOrbit,
        surface: SurfacePoint?,
        tattooWidth: Float?
    ) -> [ExportShot] {
        let front = wholeBody(yaw: 0)
        guard let regions else { return [front] }

        switch angle {
        case .current:
            let height = 2 * current.distance * tan(screenFieldOfView / 2)
            return [ExportShot(orbit: current, framing: .box(width: height * screenAspect, height: height))]
        case .front:
            return [front]
        case .back:
            return [wholeBody(yaw: .pi)]
        case .frontAndBack:
            return [front, wholeBody(yaw: .pi)]
        case .rightSide:
            return [wholeBody(yaw: -.pi / 2)]
        case .leftSide:
            return [wholeBody(yaw: .pi / 2)]
        case .chest, .rightArm, .leftArm, .rightLeg, .leftLeg:
            return [regionShot(angle, regions: regions)]
        case .tattoo, .skinTones:
            let shot = surface.map { tattooShot($0, width: tattooWidth ?? 0.08) } ?? front
            guard case .skinTones = angle else { return [shot] }
            return SkinTone.allCases.map { tone in
                var toned = shot
                toned.skinTone = tone
                return toned
            }
        }
    }

    private static func wholeBody(yaw: Float) -> ExportShot {
        ExportShot(orbit: CameraOrbit(yaw: yaw, pitch: 0.05), framing: .wholeBody)
    }

    /// Braços e pernas são vistos um pouco de lado, do lado deles, para mostrar a face de fora.
    private static func regionShot(_ angle: ExportAngle, regions: BodyRegions) -> ExportShot {
        let height = regions.height
        switch angle {
        case .rightArm:
            return shot(at: regions.rightArm, yaw: -0.45, pitch: 0.15, width: height * 0.36, height: height * 0.36)
        case .leftArm:
            return shot(at: regions.leftArm, yaw: 0.45, pitch: 0.15, width: height * 0.36, height: height * 0.36)
        case .rightLeg:
            return shot(at: regions.rightLeg, yaw: -0.3, pitch: 0.1, width: height * 0.25, height: height * 0.62)
        case .leftLeg:
            return shot(at: regions.leftLeg, yaw: 0.3, pitch: 0.1, width: height * 0.25, height: height * 0.62)
        default:
            return shot(at: regions.chest, yaw: 0, pitch: 0.1, width: height * 0.3, height: height * 0.22)
        }
    }

    /// De frente para a pele: a câmera fica na direção da normal, a tatuagem ocupando o meio da imagem.
    private static func tattooShot(_ surface: SurfacePoint, width: Float) -> ExportShot {
        let normal = surface.normal
        let yaw = atan2(normal.x, normal.z)
        let pitch = min(max(asin(min(max(normal.y, -1), 1)), -0.8), 0.8)
        let side = min(max(width * 2.5, 0.2), 0.8)
        return shot(at: surface.position, yaw: yaw, pitch: pitch, width: side, height: side)
    }

    private static func shot(
        at target: SIMD3<Float>, yaw: Float, pitch: Float, width: Float, height: Float
    ) -> ExportShot {
        ExportShot(
            orbit: CameraOrbit(yaw: yaw, pitch: pitch, target: target),
            framing: .box(width: width, height: height)
        )
    }

    /// Distância para uma caixa `width` × `height` caber numa imagem com essa proporção (largura/altura).
    static func distance(toFitWidth width: Float, height: Float, aspect: Float) -> Float {
        let tangent = tan(fieldOfView / 2)
        return max((height / 2) / tangent, (width / 2) / (tangent * aspect))
    }

    /// Distância para o corpo inteiro (caixa `size`) caber com 8% de folga, visto pelo ângulo `yaw`.
    static func wholeBodyDistance(size: SIMD3<Float>, yaw: Float, aspect: Float) -> Float {
        let margin: Float = 1.08
        let visibleWidth = abs(cos(yaw)) * size.x + abs(sin(yaw)) * size.z
        let depth = abs(sin(yaw)) * size.x + abs(cos(yaw)) * size.z
        let tangent = tan(fieldOfView / 2)
        let fit = max((size.y * margin / 2) / tangent, (visibleWidth * margin / 2) / (tangent * aspect))
        return fit + depth / 2
    }
}
