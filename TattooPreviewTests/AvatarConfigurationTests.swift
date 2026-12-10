import Foundation
import Testing
@testable import TattooPreview

struct AvatarConfigurationTests {
    @Test func defaultsAreInsideRanges() {
        let configuration = AvatarConfiguration()

        #expect(AvatarConfiguration.weightRange.contains(configuration.weight))
        #expect(AvatarConfiguration.heightRange.contains(configuration.height))
        #expect(configuration.bodyScale == 1)
    }

    @Test func bodyScaleFollowsHeight() {
        let configuration = AvatarConfiguration(height: AvatarConfiguration.modelHeight / 2)

        #expect(abs(configuration.bodyScale - 0.5) < 1e-6)
    }

    @Test func decodesSavedStateWithoutHeight() throws {
        let json = Data(#"{"weight": 0.3, "skinTone": 2}"#.utf8)

        let configuration = try JSONDecoder().decode(AvatarConfiguration.self, from: json)

        #expect(configuration.height == AvatarConfiguration.modelHeight)
    }

    @Test func roundTripsThroughJSON() throws {
        let configuration = AvatarConfiguration(weight: -0.4, skinTone: .typeV, height: 1.62)

        let data = try JSONEncoder().encode(configuration)

        #expect(try JSONDecoder().decode(AvatarConfiguration.self, from: data) == configuration)
    }
}
