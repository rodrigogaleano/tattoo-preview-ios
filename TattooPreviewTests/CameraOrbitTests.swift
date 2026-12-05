import Foundation
import simd
import Testing
@testable import TattooPreview

struct CameraOrbitTests {
    @Test func startsInFrontOfTheAvatar() {
        let position = CameraOrbit().position

        #expect(abs(position.x) < 1e-6)
        #expect(abs(position.y) < 1e-6)
        #expect(abs(position.z - 2.6) < 1e-6)
    }

    @Test func draggingRightMovesTheCameraLeft() {
        let orbit = CameraOrbit().dragged(by: [100, 0])

        #expect(orbit.position.x < 0)
        #expect(abs(orbit.yaw - -0.8) < 1e-6)
    }

    @Test func draggingDownRaisesTheCamera() {
        let orbit = CameraOrbit().dragged(by: [0, 50])

        #expect(orbit.position.y > 0)
    }

    @Test func pitchIsClampedSoTheCameraNeverFlips() {
        #expect(CameraOrbit().dragged(by: [0, 10_000]).pitch == CameraOrbit.pitchRange.upperBound)
        #expect(CameraOrbit().dragged(by: [0, -10_000]).pitch == CameraOrbit.pitchRange.lowerBound)
    }

    @Test func distanceStaysWhileOrbiting() {
        let orbit = CameraOrbit().dragged(by: [300, 80])

        #expect(abs(simd_length(orbit.position) - 2.6) < 1e-5)
    }

    @Test func pinchingOutZoomsInWithinLimits() {
        #expect(abs(CameraOrbit().zoomed(by: 2).distance - 1.3) < 1e-6)
        #expect(CameraOrbit().zoomed(by: 100).distance == CameraOrbit.distanceRange.lowerBound)
        #expect(CameraOrbit().zoomed(by: 0.01).distance == CameraOrbit.distanceRange.upperBound)
        #expect(CameraOrbit().zoomed(by: 0) == CameraOrbit())
    }
}
