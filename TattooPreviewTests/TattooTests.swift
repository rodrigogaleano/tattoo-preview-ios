import CoreGraphics
import Foundation
import Testing
@testable import TattooPreview

struct TattooTests {
    /// Arte 2:1; com densidade 1 e 0,2 m de largura, ocupa 0,2 × 0,1 em UV.
    private func tattoo(rotation: Float = 0) throws -> Tattoo {
        let image = try TattooImageDecoder.decode(try TestImages.png(width: 20, height: 10))
        return Tattoo(
            artwork: TattooArtwork(image: image),
            placement: TattooPlacement(uv: [0.5, 0.5], uvUnitsPerMeter: 1, width: 0.2, rotation: rotation, opacity: 1)
        )
    }

    @Test func uvSizeFollowsArtworkAspect() throws {
        let size = try tattoo().uvSize

        #expect(abs(size.x - 0.2) < 1e-6)
        #expect(abs(size.y - 0.1) < 1e-6)
    }

    @Test func containsPointsInsideTheRectangle() throws {
        let tattoo = try tattoo()

        #expect(tattoo.contains([0.5, 0.5]))
        #expect(tattoo.contains([0.59, 0.54]))
        #expect(!tattoo.contains([0.5, 0.56]))
        #expect(!tattoo.contains([0.61, 0.5]))
    }

    @Test func containsFollowsRotation() throws {
        let tattoo = try tattoo(rotation: .pi / 2)

        #expect(tattoo.contains([0.5, 0.59]))
        #expect(!tattoo.contains([0.59, 0.5]))
    }
}
