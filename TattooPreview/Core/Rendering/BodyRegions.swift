import Foundation
import simd

/// Centros aproximados das partes do corpo, tirados dos vértices do avatar na pose padrão (em A,
/// braços afastados do tronco). Serve para enquadrar a câmera, não precisa de precisão anatômica.
nonisolated struct BodyRegions: Equatable {
    var minimum: SIMD3<Float>
    var maximum: SIMD3<Float>
    var rightArm: SIMD3<Float>
    var leftArm: SIMD3<Float>
    var rightLeg: SIMD3<Float>
    var leftLeg: SIMD3<Float>
    var chest: SIMD3<Float>

    var height: Float {
        maximum.y - minimum.y
    }

    /// Tronco até `armThreshold` da linha do meio em x; além disso é braço. Pernas ficam abaixo de
    /// `crotchRatio` da altura. A pessoa olha para +z, então o lado direito dela fica em x negativo.
    init?(positions: [SIMD3<Float>]) {
        guard var minimum = positions.first else { return nil }
        var maximum = minimum
        for position in positions {
            minimum = simd_min(minimum, position)
            maximum = simd_max(maximum, position)
        }
        let height = maximum.y - minimum.y
        let middle = (minimum.x + maximum.x) / 2
        let armThreshold = height * 0.15
        let crotch = minimum.y + height * 0.45

        func center(_ belongs: (SIMD3<Float>) -> Bool) -> SIMD3<Float>? {
            var low = SIMD3<Float>(repeating: .infinity)
            var high = SIMD3<Float>(repeating: -.infinity)
            for position in positions where belongs(position) {
                low = simd_min(low, position)
                high = simd_max(high, position)
            }
            return low.x.isFinite ? (low + high) / 2 : nil
        }

        guard let rightArm = center({ $0.x < middle - armThreshold }),
              let leftArm = center({ $0.x > middle + armThreshold }),
              let rightLeg = center({ $0.y < crotch && $0.x < middle && $0.x > middle - armThreshold }),
              let leftLeg = center({ $0.y < crotch && $0.x >= middle && $0.x < middle + armThreshold })
        else { return nil }

        self.minimum = minimum
        self.maximum = maximum
        self.rightArm = rightArm
        self.leftArm = leftArm
        self.rightLeg = rightLeg
        self.leftLeg = leftLeg
        chest = [middle, minimum.y + height * 0.72, (minimum.z + maximum.z) / 2]
    }
}
