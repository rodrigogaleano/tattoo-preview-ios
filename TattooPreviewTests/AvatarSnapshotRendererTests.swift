import RealityKit
import Testing
import UIKit
@testable import TattooPreview

@MainActor
struct AvatarSnapshotRendererTests {
    private func scene() -> (root: Entity, box: ModelEntity) {
        let root = Entity()
        let box = ModelEntity(mesh: .generateBox(size: 0.5), materials: [SimpleMaterial()])
        root.addChild(box)
        return (root, box)
    }

    private let front = ExportShot(orbit: CameraOrbit(), framing: .wholeBody)
    private let back = ExportShot(orbit: CameraOrbit(yaw: .pi), framing: .wholeBody)

    @Test func splitsTheCanvasBetweenShots() async throws {
        let images = try await AvatarSnapshotRenderer.render(
            [front, back], of: scene().root, canvasWidth: 1_080, canvasHeight: 1_920
        )

        #expect(images.count == 2)
        #expect(images.allSatisfy { $0.width == 540 && $0.height == 1_920 })
    }

    @Test func backgroundIsTransparent() async throws {
        let image = try #require(try await AvatarSnapshotRenderer.render(
            [front], of: scene().root, canvasWidth: 200, canvasHeight: 200
        ).first)

        #expect(alpha(of: image, column: 2, row: 2) == 0)
        #expect(alpha(of: image, column: 100, row: 100) == 255)
    }

    @Test func leavesTheOriginalSceneUntouched() async throws {
        let (root, box) = scene()

        _ = try await AvatarSnapshotRenderer.render([front, back], of: root, canvasWidth: 200, canvasHeight: 200)

        #expect(root.children.count == 1)
        #expect(box.parent === root)
    }

    private func alpha(of image: CGImage, column: Int, row: Int) -> UInt8 {
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        let frame = CGRect(x: -column, y: -(image.height - 1 - row), width: image.width, height: image.height)
        context?.draw(image, in: frame)
        return pixel[3]
    }
}
