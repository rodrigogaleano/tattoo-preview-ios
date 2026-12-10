import Metal
import RealityKit
import UIKit

/// Fotos do avatar fora da tela, com fundo transparente, para a exportação compor depois.
/// Renderiza uma cópia da cena para não mexer na câmera que o usuário está vendo. Quem gira é o
/// corpo, não a câmera: as luzes ficam do lado da câmera e qualquer ângulo sai iluminado.
enum AvatarSnapshotRenderer {
    enum SnapshotError: Error {
        case metalUnavailable
        case unreadableTexture
    }

    /// Uma imagem por foto, todas do tamanho de uma célula do quadro (`ExportLayout`).
    static func render(
        _ shots: [ExportShot],
        of root: Entity,
        cellWidth width: Int,
        cellHeight height: Int
    ) async throws -> [CGImage] {
        guard let device = MTLCreateSystemDefaultDevice() else { throw SnapshotError.metalUnavailable }
        guard !shots.isEmpty else { return [] }
        let aspect = Float(width) / Float(height)

        let renderer = try RealityRenderer()
        let scene = root.clone(recursive: true)
        let turntable = Entity()
        for child in Array(scene.children) where !child.components.has(DirectionalLightComponent.self) {
            turntable.addChild(child, preservingWorldTransform: true)
        }
        scene.addChild(turntable)
        let bodySize = turntable.visualBounds(relativeTo: scene).extents
        let camera = PerspectiveCamera()
        camera.camera.fieldOfViewInDegrees = ExportFraming.fieldOfView * 180 / .pi
        scene.addChild(camera)
        renderer.entities.append(scene)
        renderer.activeCamera = camera
        renderer.cameraSettings.colorBackground = .color(CGColor(gray: 0, alpha: 0))
        renderer.lighting.resource = try? await ambientLight()
        let body = AvatarSceneController.firstModelEntity(in: turntable)
        let originalMaterials = body?.components[ModelComponent.self]?.materials ?? []

        var images: [CGImage] = []
        for shot in shots {
            if let body { tint(body, with: shot.skinTone, original: originalMaterials) }
            let yaw = shot.orbit.yaw
            let rotation = simd_quatf(angle: -yaw, axis: [0, 1, 0])
            turntable.orientation = rotation
            var orbit = shot.orbit
            orbit.yaw = 0
            orbit.target = rotation.act(shot.orbit.target)
            switch shot.framing {
            case .wholeBody:
                orbit.target = .zero
                orbit.distance = ExportFraming.wholeBodyDistance(size: bodySize, yaw: yaw, aspect: aspect)
            case let .box(width, height):
                orbit.distance = ExportFraming.distance(toFitWidth: width, height: height, aspect: aspect)
            }
            camera.look(at: orbit.target, from: orbit.position, relativeTo: scene)
            images.append(try await render(renderer, width: width, height: height, on: device))
        }
        return images
    }

    /// Troca só a cor do material, mantendo a textura com as tatuagens: a tinta escurece junto
    /// com a pele, como no editor. Sem tom, volta ao material do avatar.
    private static func tint(_ body: Entity, with tone: SkinTone?, original: [any Material]) {
        guard var model = body.components[ModelComponent.self] else { return }
        model.materials = original.map { material in
            guard let tone, var physical = material as? PhysicallyBasedMaterial else { return material }
            physical.baseColor.tint = tone.color
            return physical
        }
        body.components.set(model)
    }

    /// Sem luz de ambiente o que fica na sombra das luzes direcionais sai preto. O editor ganha uma
    /// do `RealityView`; aqui é um céu neutro, mais claro em cima que embaixo, como num estúdio.
    private static func ambientLight() async throws -> EnvironmentResource {
        if let cachedAmbientLight { return cachedAmbientLight }
        let width = 32
        let height = 16
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        for row in 0..<height {
            let shade = UInt8(200 - 110 * row / (height - 1))
            for column in 0..<width {
                let index = (row * width + column) * 4
                pixels[index] = shade
                pixels[index + 1] = shade
                pixels[index + 2] = shade
            }
        }
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              ),
              let image = context.makeImage()
        else { throw SnapshotError.unreadableTexture }
        let resource = try await EnvironmentResource(equirectangular: image, options: .init())
        cachedAmbientLight = resource
        return resource
    }

    @MainActor private static var cachedAmbientLight: EnvironmentResource?

    private static func render(
        _ renderer: RealityRenderer,
        width: Int,
        height: Int,
        on device: any MTLDevice
    ) async throws -> CGImage {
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
        return try image(from: texture, width: width, height: height)
    }

    private static func image(from texture: any MTLTexture, width: Int, height: Int) throws -> CGImage {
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
}
