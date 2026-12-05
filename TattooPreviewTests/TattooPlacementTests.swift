import Foundation
import Testing
@testable import TattooPreview

struct TattooPlacementTests {
    @Test func uvWidthConvertsPhysicalWidthByDensity() {
        let placement = TattooPlacement(uv: [0.5, 0.5], uvUnitsPerMeter: 0.6, width: 0.1, rotation: 0, opacity: 1)

        #expect(abs(placement.uvWidth - 0.06) < 1e-6)
    }

    @Test func roundTripsThroughJSON() throws {
        let placement = TattooPlacement(uv: [0.2, 0.7], uvUnitsPerMeter: 0.4, width: 0.12, rotation: 1.2, opacity: 0.5)

        let data = try JSONEncoder().encode(placement)

        #expect(try JSONDecoder().decode(TattooPlacement.self, from: data) == placement)
    }
}
