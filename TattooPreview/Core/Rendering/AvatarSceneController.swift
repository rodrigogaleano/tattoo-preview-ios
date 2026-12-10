import Foundation
import RealityKit
import UIKit

nonisolated enum TattooTextureQuality: Hashable {
    case preview
    case full

    var size: Int {
        switch self {
        case .preview: 1024
        case .full: 2048
        }
    }
}

final class AvatarSceneController {
    let root = Entity()

    private let camera = PerspectiveCamera()
    private var body: Entity?
    private var bodyMesh: DeformableMesh?
    private var hitTester: MeshHitTester?
    private var bodyRegions: BodyRegions?
    private var configuration = AvatarConfiguration()
    private var skinTexture: TextureResource?
    private var textures: [TattooTextureQuality: TextureResource] = [:]

    init() {
        root.addChild(camera)
        apply(CameraOrbit())
        addLights()
    }

    func loadAvatar() async throws {
        let avatar = try await Entity(named: "avatar", in: .main)
        let bounds = avatar.visualBounds(relativeTo: nil)
        avatar.position = -bounds.center
        root.addChild(avatar)

        body = Self.firstModelEntity(in: avatar)
        if let body {
            bodyMesh = Self.makeDeformableMesh(from: body, relativeTo: root)
        }
        applyWeight()
        applyMaterial()
    }

    func apply(_ newConfiguration: AvatarConfiguration) {
        let old = configuration
        configuration = newConfiguration
        if old.weight != newConfiguration.weight { applyWeight() }
        if old.skinTone != newConfiguration.skinTone { applyMaterial() }
    }

    /// Animado só em saltos (foco); durante um gesto a câmera segue o dedo sem atraso.
    func apply(_ orbit: CameraOrbit, animated: Bool = false) {
        camera.stopAllAnimations()
        let start = camera.transform
        camera.look(at: orbit.target, from: orbit.position, relativeTo: root)
        guard animated else { return }
        let destination = camera.transform
        camera.transform = start
        camera.move(to: destination, relativeTo: root, duration: 0.35, timingFunction: .easeInOut)
    }

    func hitTest(origin: SIMD3<Float>, direction: SIMD3<Float>) -> MeshHit? {
        currentHitTester()?.hit(origin: origin, direction: direction)
    }

    /// Fotos para a vista escolhida, com o corpo no peso atual. `current` é a câmera da tela.
    func exportShots(for angle: ExportAngle, current: CameraOrbit, tattoos: [Tattoo]) -> [ExportShot] {
        let tester = currentHitTester()
        if bodyRegions == nil, let tester {
            bodyRegions = BodyRegions(positions: tester.vertexPositions)
        }
        var surface: SurfacePoint?
        var tattooWidth: Float?
        if case .tattoo(let id) = angle, let tattoo = tattoos.first(where: { $0.id == id }) {
            surface = tester?.surfacePoint(at: tattoo.placement.uv)
            tattooWidth = tattoo.placement.width
        }
        return ExportFraming.shots(
            for: angle, regions: bodyRegions, current: current, surface: surface, tattooWidth: tattooWidth
        )
    }

    private func currentHitTester() -> MeshHitTester? {
        if hitTester == nil {
            hitTester = bodyMesh?.hitTester(weights: blendShapeWeights)
        }
        return hitTester
    }

    /// Durante um gesto use `.preview`: compor e enviar 2048² a cada quadro trava o gesto.
    func applyTattoos(
        _ tattoos: [Tattoo],
        highlighting selectedID: UUID?,
        quality: TattooTextureQuality
    ) throws {
        guard !tattoos.isEmpty else {
            skinTexture = nil
            applyMaterial()
            return
        }
        guard let image = TattooCompositor.compose(tattoos, highlighting: selectedID, size: quality.size)
        else { return }

        // Uma textura por qualidade: `replace` reaproveita a memória só com o mesmo tamanho.
        let options = TextureResource.CreateOptions(semantic: .color)
        if let texture = textures[quality] {
            try texture.replace(withImage: image, options: options)
        } else {
            textures[quality] = try TextureResource(image: image, options: options)
        }
        skinTexture = textures[quality]
        applyMaterial()
    }

    private var blendShapeWeights: [String: Float] {
        ["weight_light": max(0, -configuration.weight), "weight_heavy": max(0, configuration.weight)]
    }

    private func applyWeight() {
        if let body {
            Self.apply(weights: blendShapeWeights, to: body)
        }
        hitTester = nil
        bodyRegions = nil
    }

    private func addLights() {
        let key = DirectionalLight()
        key.light.intensity = 3_000
        key.look(at: .zero, from: [1, 2, 2], relativeTo: nil)
        root.addChild(key)

        let fill = DirectionalLight()
        fill.light.intensity = 1_000
        fill.look(at: .zero, from: [-2, 1, -1], relativeTo: nil)
        root.addChild(fill)
    }

    private func applyMaterial() {
        guard let body, var model = body.components[ModelComponent.self] else { return }
        let tint = configuration.skinTone.color

        var material = PhysicallyBasedMaterial()
        if let skinTexture {
            material.baseColor = .init(tint: tint, texture: .init(skinTexture))
        } else {
            material.baseColor = .init(tint: tint)
        }
        material.roughness = 0.6
        model.materials = model.materials.map { _ in material }
        body.components.set(model)
    }

    private static func apply(weights: [String: Float], to entity: Entity) {
        var component = entity.components[BlendShapeWeightsComponent.self]
        if component == nil, let mesh = entity.components[ModelComponent.self]?.mesh {
            component = BlendShapeWeightsComponent(weightsMapping: BlendShapeWeightsMapping(meshResource: mesh))
        }
        guard var component else { return }
        for index in component.weightSet.indices {
            var data = component.weightSet[index]
            for (position, name) in data.weightNames.enumerated() {
                data.weights[position] = weights[name] ?? 0
            }
            component.weightSet[index] = data
        }
        entity.components.set(component)
    }

    static func firstModelEntity(in entity: Entity) -> Entity? {
        if entity.components.has(ModelComponent.self) {
            return entity
        }
        for child in entity.children {
            if let model = firstModelEntity(in: child) {
                return model
            }
        }
        return nil
    }

    /// Cópia na CPU com a transform de cada instância já aplicada.
    static func makeDeformableMesh(from entity: Entity, relativeTo reference: Entity?) -> DeformableMesh? {
        guard let mesh = entity.components[ModelComponent.self]?.mesh else { return nil }
        var result = DeformableMesh(
            positions: [], uvs: [], indices: [], blendShapeOffsets: [:],
            transform: entity.transformMatrix(relativeTo: reference)
        )

        for instance in mesh.contents.instances {
            guard let model = mesh.contents.models[instance.model] else { continue }
            let linear = simd_float3x3(
                instance.transform.columns.0.xyz, instance.transform.columns.1.xyz, instance.transform.columns.2.xyz
            )
            for part in model.parts {
                guard let uvs = part.textureCoordinates?.elements,
                      let indices = part.triangleIndices?.elements else { continue }
                let positions = part.positions.elements
                guard uvs.count == positions.count else { continue }

                let base = UInt32(result.positions.count)
                result.positions += positions.map { (instance.transform * SIMD4<Float>($0, 1)).xyz }
                result.uvs += uvs
                result.indices += indices.map { $0 + base }

                for name in part.blendShapeNames {
                    let offsets = part.blendShapeOffsets(named: name)?.elements.map { linear * $0 }
                        ?? Array(repeating: .zero, count: positions.count)
                    var accumulated = result.blendShapeOffsets[name]
                        ?? Array(repeating: .zero, count: Int(base))
                    accumulated += offsets
                    result.blendShapeOffsets[name] = accumulated
                }
            }
        }
        return result.positions.isEmpty ? nil : result
    }
}

private extension SIMD4 where Scalar == Float {
    var xyz: SIMD3<Float> { SIMD3(x, y, z) }
}
