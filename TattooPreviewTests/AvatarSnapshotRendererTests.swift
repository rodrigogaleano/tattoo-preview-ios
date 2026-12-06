import RealityKit
import Testing
import UIKit
@testable import TattooPreview

@MainActor
struct AvatarSnapshotRendererTests {
    @Test func rendersFrontAndBackSideBySide() async throws {
        let root = Entity()
        root.addChild(ModelEntity(mesh: .generateBox(size: 0.5), materials: [SimpleMaterial()]))

        let image = try await AvatarSnapshotRenderer.frontAndBack(of: root, background: UIColor.white.cgColor)

        #expect(image.size == CGSize(width: 1_200, height: 1_100))
    }

    @Test func leavesTheOriginalSceneUntouched() async throws {
        let root = Entity()
        let box = ModelEntity(mesh: .generateBox(size: 0.5), materials: [SimpleMaterial()])
        root.addChild(box)

        _ = try await AvatarSnapshotRenderer.frontAndBack(of: root, background: UIColor.white.cgColor)

        #expect(root.children.count == 1)
        #expect(box.parent === root)
    }
}
