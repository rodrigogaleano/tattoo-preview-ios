import Foundation

nonisolated enum AvatarLoadState: Equatable {
    case loading
    case loaded
    case failed
}

@Observable
final class EditorViewModel {
    static let defaultTattooWidth: Float = 0.08
    static let defaultTattooOpacity: Float = 0.9

    private(set) var avatarState: AvatarLoadState = .loading
    private(set) var artwork: TattooArtwork?
    private(set) var placement: TattooPlacement?
    var avatar = AvatarConfiguration()
    var isAdjustingAvatar = false
    var isShowingImportError = false

    /// Com a arte importada, falta o usuário tocar no corpo para posicioná-la.
    var isAwaitingPlacement: Bool {
        artwork != nil && placement == nil
    }

    func avatarDidLoad() {
        avatarState = .loaded
    }

    func avatarDidFail() {
        avatarState = .failed
    }

    /// Mantém a posição atual ao trocar de arte; em caso de falha, a arte anterior continua.
    func importTattoo(_ loadData: () async throws -> Data) async {
        do {
            let image = try TattooImageDecoder.decode(try await loadData())
            artwork = TattooArtwork(image: image)
        } catch {
            isShowingImportError = true
        }
    }

    /// Largura padrão em metros convertida pela densidade de UV no ponto tocado.
    func placeTattoo(at uv: SIMD2<Float>, uvUnitsPerMeter: Float) {
        guard artwork != nil else { return }
        placement = TattooPlacement(
            uv: uv,
            size: Self.defaultTattooWidth * uvUnitsPerMeter,
            rotation: placement?.rotation ?? 0,
            opacity: placement?.opacity ?? Self.defaultTattooOpacity
        )
    }

    func removeTattoo() {
        artwork = nil
        placement = nil
    }
}
