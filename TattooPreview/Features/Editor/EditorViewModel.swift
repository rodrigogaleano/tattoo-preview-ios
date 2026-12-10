import CoreGraphics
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
    private(set) var board = TattooBoard()
    /// Artes importadas, ainda não necessariamente no corpo.
    private(set) var library: [LibraryArtwork] = []
    /// Arte escolhida na biblioteca que espera um toque no corpo para virar tatuagem.
    private(set) var pendingArtwork: TattooArtwork?
    /// Tatuagem em edição: a câmera fica parada e os gestos agem sobre ela.
    private(set) var selectedTattooID: UUID?
    var avatar = AvatarConfiguration()
    /// @ do estúdio nas imagens exportadas, guardado sem o "@".
    var studioHandle = ""
    var isAdjustingAvatar = false
    var isShowingImportError = false

    /// Distância em UV entre o centro da tatuagem e o dedo, para ela não pular para baixo do dedo.
    private var dragOffset: SIMD2<Float>?
    /// Posição no início da pinça/rotação; o gesto informa valores acumulados desde ali.
    private var transformBase: TattooPlacement?
    private var isAdjustingOpacity = false
    private let store: any EditorStore
    private let backgroundRemover: any ArtworkBackgroundRemover

    /// Já começa no último estado salvo, antes da view aparecer.
    init(store: any EditorStore, backgroundRemover: any ArtworkBackgroundRemover) {
        self.store = store
        self.backgroundRemover = backgroundRemover
        restore()
    }

    /// As que estão no corpo agora: as que o usuário já tem mais as novas do plano atual.
    var tattoos: [Tattoo] {
        board.visibleTattoos
    }

    var isAwaitingPlacement: Bool {
        pendingArtwork != nil
    }

    var isEditingTattoo: Bool {
        selectedTattooID != nil
    }

    var selectedTattoo: Tattoo? {
        selectedTattooID.flatMap(board.tattoo)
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
            guard let tattoo = selectedTattoo, tattoo.isExisting != newValue else { return }
            board.setExisting(tattoo.id, newValue)
            resetGestures()
            saveState()
        }
    }

    var tattooOpacity: Float {
        get { selectedTattoo?.placement.opacity ?? Self.defaultTattooOpacity }
        set { updateSelected { $0.opacity = newValue.clamped(to: TattooPlacement.opacityRange) } }
    }

    /// Largura × altura da selecionada em cm, no corpo com a altura escolhida.
    var selectedTattooSize: SIMD2<Float>? {
        selectedTattoo?.sizeInCentimeters(bodyScale: avatar.bodyScale)
    }

    /// A selecionada, se não estiver travada.
    private var editableTattoo: Tattoo? {
        selectedTattoo.flatMap { $0.isExisting ? nil : $0 }
    }

    /// Falha ao salvar não interrompe o uso: na pior hipótese o app reabre como antes.
    func saveState() {
        let saved = board.tattoos.map {
            SavedTattoo(id: $0.id, placement: $0.placement, isExisting: $0.isExisting, planID: $0.planID)
        }
        let state = EditorState(
            avatar: avatar,
            tattoos: saved,
            plans: board.plans,
            currentPlanID: board.currentPlanID,
            library: library.map(\.id),
            studioHandle: studioHandle
        )
        do {
            try store.saveState(state)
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

    /// Largura digitada; a altura segue a proporção da arte.
    func setSelectedTattooWidth(centimeters: Float) {
        guard centimeters > 0 else { return }
        let width = centimeters / 100 / avatar.bodyScale
        updateSelected { $0.width = width.clamped(to: TattooPlacement.widthRange) }
    }

    func endTransform() {
        transformBase = nil
    }

    func opacityEditingChanged(_ isEditing: Bool) {
        isAdjustingOpacity = isEditing && editableTattoo != nil
    }

    func removeSelectedTattoo() {
        guard let id = editableTattoo?.id else { return }
        board.remove(id)
        deleteArtwork(id: id)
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
        board.add(tattoo)
        saveArtwork(tattoo.artwork, id: tattoo.id)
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
        guard let id = editableTattoo?.id else { return }
        board.update(id) { change(&$0.placement) }
    }

    /// Tatuagem ou arte da biblioteca cuja imagem não pode ser lida é descartada.
    private func restore() {
        let stored = store.load()
        guard let state = stored.state else { return }
        avatar = state.avatar
        studioHandle = state.studioHandle
        func image(_ id: UUID) -> CGImage? {
            stored.artworks[id].flatMap { try? TattooImageDecoder.decode($0) }
        }
        library = state.library.compactMap { id in
            image(id).map { LibraryArtwork(id: id, artwork: TattooArtwork(image: $0)) }
        }
        let tattoos = state.tattoos.compactMap { saved -> Tattoo? in
            guard let image = image(saved.id) else { return nil }
            return Tattoo(
                id: saved.id,
                artwork: TattooArtwork(image: image),
                placement: saved.placement,
                isExisting: saved.isExisting,
                planID: saved.planID
            )
        }
        board = TattooBoard(tattoos: tattoos, plans: state.plans, currentPlanID: state.currentPlanID)
    }

    /// Salva a arte já reduzida, não o arquivo original importado.
    private func saveArtwork(_ artwork: TattooArtwork, id: UUID) {
        guard let png = TattooImageEncoder.png(artwork.image) else { return }
        do {
            try store.saveArtwork(png, id: id)
        } catch {
            Self.logger.error("Falha ao salvar a arte: \(error)")
        }
    }

    private func deleteArtwork(id: UUID) {
        do {
            try store.deleteArtwork(id: id)
        } catch {
            Self.logger.error("Falha ao apagar a arte: \(error)")
        }
    }
}

// MARK: - Planos

/// Trocar, criar, duplicar ou apagar plano encerra a edição e salva na hora.
extension EditorViewModel {
    var plans: [TattooPlan] {
        board.plans
    }

    var currentPlan: TattooPlan {
        board.currentPlan
    }

    var canRemovePlan: Bool {
        board.plans.count > 1
    }

    func selectPlan(_ id: UUID) {
        guard id != board.currentPlanID else { return }
        changePlans { $0.selectPlan(id) }
    }

    func addPlan() {
        changePlans { $0.addPlan() }
    }

    func renamePlan(_ id: UUID, to name: String) {
        changePlans { $0.renamePlan(id, to: name) }
    }

    func duplicateCurrentPlan() {
        var copies: [Tattoo] = []
        changePlans { copies = $0.duplicateCurrentPlan() }
        copies.forEach { saveArtwork($0.artwork, id: $0.id) }
    }

    func removeCurrentPlan() {
        var removed: [UUID] = []
        changePlans { removed = $0.removeCurrentPlan() }
        removed.forEach { deleteArtwork(id: $0) }
    }

    private func changePlans(_ change: (inout TattooBoard) -> Void) {
        selectedTattooID = nil
        resetGestures()
        change(&board)
        saveState()
    }
}

// MARK: - Biblioteca

extension EditorViewModel {
    /// Cada imagem que abre entra na biblioteca, já sem fundo. Se alguma falhar, as outras ficam e o erro aparece.
    func importArtworks(_ loaders: [() async throws -> Data]) async {
        var hasFailure = false
        for load in loaders {
            do {
                let decoded = try TattooImageDecoder.decode(try await load())
                addToLibrary(await backgroundRemover.removingBackground(from: decoded), saving: false)
            } catch {
                hasFailure = true
            }
        }
        if hasFailure { isShowingImportError = true }
        saveState()
    }

    /// Arte já pronta, como a tatuagem tirada de uma foto: entra sem recorte de fundo.
    func addToLibrary(_ image: CGImage, saving: Bool = true) {
        let item = LibraryArtwork(artwork: TattooArtwork(image: image))
        library.append(item)
        saveArtwork(item.artwork, id: item.id)
        if saving { saveState() }
    }

    /// A arte escolhida espera um toque no corpo para virar tatuagem.
    func pickFromLibrary(_ id: UUID) {
        guard let item = library.first(where: { $0.id == id }) else { return }
        if isEditingTattoo { endEditing() }
        pendingArtwork = item.artwork
    }

    func removeFromLibrary(_ id: UUID) {
        library.removeAll { $0.id == id }
        deleteArtwork(id: id)
        saveState()
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}
