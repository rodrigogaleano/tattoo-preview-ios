import Metal
import RealityKit
import UIKit

/// Foto do avatar fora da tela, de frente e de costas lado a lado, para compartilhar.
/// Renderiza uma cópia da cena para não mexer na câmera que o usuário está vendo. De costas
/// quem gira é o corpo, não a câmera: as luzes ficam de frente e as costas saem iluminadas.
enum AvatarSnapshotRenderer {
    enum SnapshotError: Error {
        case metalUnavailable
        case unreadableTexture
    }

    private static let width = 600
    private static let height = 1_100
    /// Mais perto que a vista inicial do app: a foto não tem barra de botões para deixar espaço.
    private static let cameraDistance: Float = 2.1

    static func frontAndBack(of root: Entity, background: CGColor) async throws -> UIImage {
        guard let device = MTLCreateSystemDefaultDevice() else { throw SnapshotError.metalUnavailable }
        let renderer = try RealityRenderer()
        let scene = root.clone(recursive: true)
        let turntable = Entity()
        for child in Array(scene.children) where !child.components.has(DirectionalLightComponent.self) {
            turntable.addChild(child, preservingWorldTransform: true)
        }
        scene.addChild(turntable)
        let camera = PerspectiveCamera()
        camera.look(at: .zero, from: CameraOrbit(distance: cameraDistance).position, relativeTo: scene)
        scene.addChild(camera)
        renderer.entities.append(scene)
        renderer.activeCamera = camera
        renderer.cameraSettings.colorBackground = .color(background)

        var views: [CGImage] = []
        for angle in [0, Float.pi] {
            turntable.orientation = simd_quatf(angle: angle, axis: [0, 1, 0])
            views.append(try await render(renderer, on: device))
        }
        return sideBySide(views)
    }

    private static func render(_ renderer: RealityRenderer, on device: any MTLDevice) async throws -> CGImage {
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(
            pixelFormat: .bgra8Unorm_srgb, width: width, height: height, mipmapped: false
        )
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        guard let texture = device.makeTexture(descriptor: descriptor) else { throw SnapshotError.metalUnavailable }

        let output = try RealityRenderer.CameraOutput(.singleProjection(colorTexture: texture))
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            do {
                try renderer.updateAndRender(deltaTime: 1.0 / 60, cameraOutput: output) { _ in
                    continuation.resume()
                }
            } catch {
                continuation.resume(throwing: error)
            }
        }
        return try image(from: texture)
    }

    private static func image(from texture: any MTLTexture) throws -> CGImage {
        let bytesPerRow = width * 4
        var bytes = [UInt8](repeating: 0, count: bytesPerRow * height)
        texture.getBytes(&bytes, bytesPerRow: bytesPerRow, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        let bitmapInfo = CGBitmapInfo(
            rawValue: CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        )
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(
                width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: bytesPerRow,
                space: space, bitmapInfo: bitmapInfo, provider: provider,
                decode: nil, shouldInterpolate: false, intent: .defaultIntent
              )
        else { throw SnapshotError.unreadableTexture }
        return image
    }

    private static func sideBySide(_ views: [CGImage]) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: width * views.count, height: height)
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            for (index, view) in views.enumerated() {
                UIImage(cgImage: view).draw(at: CGPoint(x: width * index, y: 0))
            }
        }
    }
}
