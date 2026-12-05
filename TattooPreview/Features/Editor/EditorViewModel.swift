import Foundation
import OSLog

nonisolated enum AvatarLoadState: Equatable {
    case loading
    case loaded
    case failed
}

@Observable
final class EditorViewModel {
    static let defaultTattooWidth: Float = 0.08
    static let defaultTattooOpacity: Float = 0.9
    private static let logger = Logger(subsystem: "com.rodrigogaleano.TattooPreview", category: "Editor")

    private(set) var avatarState: AvatarLoadState = .loading
    private(set) var artwork: TattooArtwork?
    private(set) var placement: TattooPlacement?
    /// No modo de edição a câmera fica parada e os gestos agem sobre a tatuagem.
    private(set) var isEditingTattoo = false
    var avatar = AvatarConfiguration()
    var isAdjustingAvatar = false
    var isShowingImportError = false

    /// Distância em UV entre o centro da tatuagem e o dedo, para ela não pular para baixo do dedo.
    private var dragOffset: SIMD2<Float>?
    /// Posição no início da pinça/rotação; o gesto informa valores acumulados desde ali.
    private var transformBase: TattooPlacement?
    private var isAdjustingOpacity = false
    private let store: any EditorStore

    /// Já começa no último estado salvo, antes da view aparecer.
    init(store: any EditorStore) {
        self.store = store
        restore()
    }

    /// Com a arte importada, falta o usuário tocar no corpo para posicioná-la.
    var isAwaitingPlacement: Bool {
        artwork != nil && placement == nil
    }

    /// Fora do modo de edição o toque fica livre, para não mover a tatuagem sem querer.
    var canPlaceByTap: Bool {
        isAwaitingPlacement || isEditingTattoo
    }

    /// Gesto em andamento: a cena pode usar uma textura mais leve até o fim.
    var isInteracting: Bool {
        dragOffset != nil || transformBase != nil || isAdjustingOpacity
    }

    var tattooOpacity: Float {
        get { placement?.opacity ?? Self.defaultTattooOpacity }
        set { placement?.opacity = newValue.clamped(to: TattooPlacement.opacityRange) }
    }

    /// Falha ao salvar não interrompe o uso: na pior hipótese o app reabre como antes.
    func saveState() {
        do {
            try store.saveState(EditorState(avatar: avatar, placement: placement))
        } catch {
            Self.logger.error("Falha ao salvar o estado: \(error)")
        }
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
            saveArtwork()
            saveState()
        } catch {
            isShowingImportError = true
        }
    }

    /// Posiciona (ou reposiciona) no ponto tocado e entra no modo de edição.
    func placeTattoo(at uv: SIMD2<Float>, uvUnitsPerMeter: Float) {
        guard canPlaceByTap else { return }
        placement = TattooPlacement(
            uv: uv,
            uvUnitsPerMeter: uvUnitsPerMeter,
            width: placement?.width ?? Self.defaultTattooWidth,
            rotation: placement?.rotation ?? 0,
            opacity: placement?.opacity ?? Self.defaultTattooOpacity
        )
        isEditingTattoo = true
    }

    func beginEditing() {
        guard placement != nil else { return }
        isEditingTattoo = true
    }

    func endEditing() {
        isEditingTattoo = false
        dragOffset = nil
        transformBase = nil
        isAdjustingOpacity = false
        saveState()
    }

    /// Arraste já iniciado: o ponto inicial não precisa mais ser resolvido.
    var isDraggingTattoo: Bool {
        dragOffset != nil
    }

    /// `start` é onde o dedo encostou. O offset sai dali, e não da primeira amostra processada,
    /// que pode chegar atrasada e faria a tatuagem andar menos que o dedo.
    func dragTattoo(from start: SIMD2<Float>?, to uv: SIMD2<Float>, uvUnitsPerMeter: Float) {
        guard isEditingTattoo, transformBase == nil, var placement else { return }
        guard let offset = dragOffset ?? start.map({ placement.uv - $0 }) else { return }
        dragOffset = offset
        placement.uv = uv + offset
        placement.uvUnitsPerMeter = uvUnitsPerMeter
        self.placement = placement
    }

    func endDrag() {
        dragOffset = nil
    }

    /// `magnification` e `rotation` são acumulados desde o início do gesto.
    /// A rotação da tela (horária) vira anti-horária no UV, por isso o sinal invertido.
    func transformTattoo(magnification: Float, rotation: Float) {
        guard isEditingTattoo, let base = transformBase ?? placement else { return }
        transformBase = base
        dragOffset = nil
        var placement = base
        placement.width = (base.width * magnification).clamped(to: TattooPlacement.widthRange)
        placement.rotation = base.rotation - rotation
        self.placement = placement
    }

    func endTransform() {
        transformBase = nil
    }

    func opacityEditingChanged(_ isEditing: Bool) {
        isAdjustingOpacity = isEditing
    }

    func removeTattoo() {
        artwork = nil
        placement = nil
        endEditing()
        saveArtwork()
    }

    /// Sem arte salva, a posição não serve para nada e é descartada.
    private func restore() {
        let stored = store.load()
        if let state = stored.state {
            avatar = state.avatar
        }
        artwork = stored.artworkPNG
            .flatMap { try? TattooImageDecoder.decode($0) }
            .map(TattooArtwork.init)
        placement = artwork == nil ? nil : stored.state?.placement
    }

    /// Salva a arte já reduzida, não o arquivo original importado.
    private func saveArtwork() {
        do {
            try store.saveArtwork(artwork.flatMap { TattooImageEncoder.png($0.image) })
        } catch {
            Self.logger.error("Falha ao salvar a arte: \(error)")
        }
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
