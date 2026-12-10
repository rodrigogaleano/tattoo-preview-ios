import Foundation
import simd
import Testing
@testable import TattooPreview

struct ExportFramingTests {
    /// Corpo em T de brinquedo: tronco e pernas no meio, braços bem para os lados, 1,7 m de altura.
    private let regions = BodyRegions(positions: [
        [0, 0.85, 0], [0, -0.85, 0], [0.1, -0.8, 0.1], [-0.1, -0.8, -0.1],
        [-0.6, 0.4, 0], [-0.35, 0.3, 0], [0.6, 0.4, 0], [0.35, 0.3, 0]
    ])

    private func shots(_ angle: ExportAngle, surface: SurfacePoint? = nil) -> [ExportShot] {
        ExportFraming.shots(for: angle, regions: regions, current: CameraOrbit(), surface: surface, tattooWidth: 0.1)
    }

    @Test func regionsFollowThePersonsSides() throws {
        let regions = try #require(regions)

        #expect(regions.rightArm.x < 0)
        #expect(regions.leftArm.x > 0)
        #expect(regions.rightLeg.x < 0 && regions.rightLeg.y < 0)
        #expect(regions.leftLeg.x > 0 && regions.leftLeg.y < 0)
        #expect(abs(regions.height - 1.7) < 1e-5)
    }

    @Test func frontAndBackAreTwoWholeBodyShots() {
        let shots = shots(.frontAndBack)

        #expect(shots.map(\.orbit.yaw) == [0, .pi])
        #expect(shots.allSatisfy { $0.framing == .wholeBody })
    }

    @Test func sidesLookFromThePersonsSide() {
        #expect(shots(.rightSide).first?.orbit.position.x ?? 0 < 0)
        #expect(shots(.leftSide).first?.orbit.position.x ?? 0 > 0)
    }

    @Test func armViewsTargetTheArm() throws {
        let regions = try #require(regions)
        let shot = try #require(shots(.rightArm).first)

        #expect(shot.orbit.target == regions.rightArm)
        #expect(shot.orbit.position.x < shot.orbit.target.x)
    }

    @Test func tattooViewFacesTheSkin() throws {
        let surface = SurfacePoint(position: [0.2, 0.1, 0.15], normal: [1, 0, 0])

        let shot = try #require(shots(.tattoo(UUID()), surface: surface).first)

        #expect(shot.orbit.target == surface.position)
        #expect(abs(shot.orbit.yaw - .pi / 2) < 1e-5)
        #expect(shot.framing == ExportShot.Framing.box(width: 0.25, height: 0.25))
    }

    @Test func skinToneGridRepeatsTheTattooShotInEveryTone() throws {
        let surface = SurfacePoint(position: [0.2, 0.1, 0.15], normal: [1, 0, 0])
        let id = UUID()
        let tattoo = try #require(shots(.tattoo(id), surface: surface).first)

        let grid = shots(.skinTones(id), surface: surface)

        #expect(grid.map(\.skinTone) == SkinTone.allCases)
        #expect(grid.allSatisfy { $0.orbit == tattoo.orbit && $0.framing == tattoo.framing })
    }

    @Test(arguments: [
        (1, ExportFormat.stories, 1, 1), (2, .stories, 2, 1), (6, .stories, 2, 3),
        (6, .feed, 2, 3), (6, .square, 3, 2)
    ])
    func layoutPlacesShotsInAGrid(count: Int, format: ExportFormat, columns: Int, rows: Int) {
        #expect(ExportLayout(count: count, format: format) == ExportLayout(columns: columns, rows: rows))
    }

    @Test func tattooNotFoundFallsBackToFront() {
        #expect(shots(.tattoo(UUID())).first == ExportShot(orbit: CameraOrbit(pitch: 0.05), framing: .wholeBody))
    }

    @Test func narrowFormatsBackAwayToFitTheWidth() {
        let size = SIMD3<Float>(1.1, 1.7, 0.3)

        let stories = ExportFraming.wholeBodyDistance(size: size, yaw: 0, aspect: 9.0 / 16)
        let square = ExportFraming.wholeBodyDistance(size: size, yaw: 0, aspect: 1)

        #expect(stories > square)
    }

    @Test func sideViewIsCloserThanFrontInAWideFrame() {
        let size = SIMD3<Float>(1.1, 1.7, 0.3)

        let front = ExportFraming.wholeBodyDistance(size: size, yaw: 0, aspect: 0.5)
        let side = ExportFraming.wholeBodyDistance(size: size, yaw: .pi / 2, aspect: 0.5)

        #expect(side < front)
    }

    @Test func legFillsTheHeightOfAStoriesImage() throws {
        let shot = try #require(shots(.leftLeg).first)
        guard case let .box(width, height) = shot.framing else {
            Issue.record("perna sem caixa")
            return
        }

        let stories = ExportFraming.distance(toFitWidth: width, height: height, aspect: 9.0 / 16)
        let byHeight = (height / 2) / tan(ExportFraming.fieldOfView / 2)

        #expect(abs(stories - byHeight) < 1e-5)
    }
}
