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
    /// Em ordem de desenho: as últimas ficam por cima.
    private(set) var tattoos: [Tattoo] = []
    /// Arte importada que espera um toque no corpo para virar tatuagem.
    private(set) var pendingArtwork: TattooArtwork?
    /// Tatuagem em edição: a câmera fica parada e os gestos agem sobre ela.
    private(set) var selectedTattooID: UUID?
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

    var isAwaitingPlacement: Bool {
        pendingArtwork != nil
    }

    var isEditingTattoo: Bool {
        selectedTattooID != nil
    }

    var selectedTattoo: Tattoo? {
        selectedIndex.map { tattoos[$0] }
    }

    /// Gesto em andamento: a cena pode usar uma textura mais leve até o fim.
    var isInteracting: Bool {
        dragOffset != nil || transformBase != nil || isAdjustingOpacity
    }

    var isDraggingTattoo: Bool {
        dragOffset != nil
    }

    /// Marcar como "já tenho" trava a tatuagem: gestos, opacidade e remoção deixam de agir sobre ela.
    var isSelectedTattooExisting: Bool {
        get { selectedTattoo?.isExisting ?? false }
        set {
            guard let index = selectedIndex, tattoos[index].isExisting != newValue else { return }
            tattoos[index].isExisting = newValue
            resetGestures()
            saveState()
        }
    }

    var tattooOpacity: Float {
        get { selectedTattoo?.placement.opacity ?? Self.defaultTattooOpacity }
        set { updateSelected { $0.opacity = newValue.clamped(to: TattooPlacement.opacityRange) } }
    }

    private var selectedIndex: Int? {
        tattoos.firstIndex { $0.id == selectedTattooID }
    }

    /// A selecionada, se não estiver travada.
    private var editableTattoo: Tattoo? {
        selectedTattoo.flatMap { $0.isExisting ? nil : $0 }
    }

    /// Falha ao salvar não interrompe o uso: na pior hipótese o app reabre como antes.
    func saveState() {
        let saved = tattoos.map { SavedTattoo(id: $0.id, placement: $0.placement, isExisting: $0.isExisting) }
        do {
            try store.saveState(EditorState(avatar: avatar, tattoos: saved))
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

    /// A arte fica pendente até o usuário tocar no corpo; em caso de falha, nada muda.
    func importTattoo(_ loadData: () async throws -> Data) async {
        do {
            let image = try TattooImageDecoder.decode(try await loadData())
            if isEditingTattoo { endEditing() }
            pendingArtwork = TattooArtwork(image: image)
        } catch {
            isShowingImportError = true
        }
    }

    func cancelPendingTattoo() {
        pendingArtwork = nil
    }

    /// Com arte pendente, posiciona uma tatuagem nova. Sem ela, seleciona a tatuagem tocada
    /// (a de cima, se houver sobreposição) ou, fora de qualquer tatuagem, encerra a edição.
    func tapBody(at uv: SIMD2<Float>, uvUnitsPerMeter: Float) {
        if let pendingArtwork {
            addTattoo(pendingArtwork, at: uv, uvUnitsPerMeter: uvUnitsPerMeter)
        } else if let touched = tattoos.last(where: { $0.contains(uv) }) {
            select(touched.id)
        } else if isEditingTattoo {
            endEditing()
        }
    }

    func tapOutsideBody() {
        if isEditingTattoo { endEditing() }
    }

    func endEditing() {
        selectedTattooID = nil
        resetGestures()
        saveState()
    }

    /// `start` é onde o dedo encostou. O offset sai dali, e não da primeira amostra processada,
    /// que pode chegar atrasada e faria a tatuagem andar menos que o dedo.
    func dragTattoo(from start: SIMD2<Float>?, to uv: SIMD2<Float>, uvUnitsPerMeter: Float) {
        guard transformBase == nil, let current = editableTattoo?.placement else { return }
        guard let offset = dragOffset ?? start.map({ current.uv - $0 }) else { return }
        dragOffset = offset
        updateSelected {
            $0.uv = uv + offset
            $0.uvUnitsPerMeter = uvUnitsPerMeter
        }
    }

    func endDrag() {
        dragOffset = nil
    }

    /// `magnification` e `rotation` são acumulados desde o início do gesto.
    /// A rotação da tela (horária) vira anti-horária no UV, por isso o sinal invertido.
    func transformTattoo(magnification: Float, rotation: Float) {
        guard let base = transformBase ?? editableTattoo?.placement else { return }
        transformBase = base
        dragOffset = nil
        updateSelected {
            $0.width = (base.width * magnification).clamped(to: TattooPlacement.widthRange)
            $0.rotation = base.rotation - rotation
        }
    }

    func endTransform() {
        transformBase = nil
    }

    func opacityEditingChanged(_ isEditing: Bool) {
        isAdjustingOpacity = isEditing && editableTattoo != nil
    }

    func removeSelectedTattoo() {
        guard let id = editableTattoo?.id else { return }
        tattoos.removeAll { $0.id == id }
        do {
            try store.deleteArtwork(id: id)
        } catch {
            Self.logger.error("Falha ao apagar a arte: \(error)")
        }
        endEditing()
    }

    private func addTattoo(_ artwork: TattooArtwork, at uv: SIMD2<Float>, uvUnitsPerMeter: Float) {
        let tattoo = Tattoo(artwork: artwork, placement: TattooPlacement(
            uv: uv,
            uvUnitsPerMeter: uvUnitsPerMeter,
            width: Self.defaultTattooWidth,
            rotation: 0,
            opacity: Self.defaultTattooOpacity
        ))
        pendingArtwork = nil
        tattoos.append(tattoo)
        saveArtwork(of: tattoo)
        select(tattoo.id)
    }

    /// Salva antes de trocar, para não perder a edição da tatuagem anterior.
    private func select(_ id: UUID) {
        guard id != selectedTattooID else { return }
        selectedTattooID = id
        resetGestures()
        saveState()
    }

    private func resetGestures() {
        dragOffset = nil
        transformBase = nil
        isAdjustingOpacity = false
    }

    private func updateSelected(_ change: (inout TattooPlacement) -> Void) {
        guard let index = selectedIndex, !tattoos[index].isExisting else { return }
        change(&tattoos[index].placement)
    }

    /// Tatuagem cuja arte não pode ser lida é descartada.
    private func restore() {
        let stored = store.load()
        guard let state = stored.state else { return }
        avatar = state.avatar
        tattoos = state.tattoos.compactMap { saved in
            guard let png = stored.artworks[saved.id], let image = try? TattooImageDecoder.decode(png) else {
                return nil
            }
            return Tattoo(
                id: saved.id,
                artwork: TattooArtwork(image: image),
                placement: saved.placement,
                isExisting: saved.isExisting
            )
        }
    }

    /// Salva a arte já reduzida, não o arquivo original importado.
    private func saveArtwork(of tattoo: Tattoo) {
        guard let png = TattooImageEncoder.png(tattoo.artwork.image) else { return }
        do {
            try store.saveArtwork(png, id: tattoo.id)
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
