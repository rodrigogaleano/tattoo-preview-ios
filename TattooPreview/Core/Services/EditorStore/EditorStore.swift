import Foundation

/// Estado salvo do editor. As artes vão em PNGs à parte, um por tatuagem.
nonisolated struct EditorState: Equatable, Codable {
    var avatar: AvatarConfiguration
    var tattoos: [SavedTattoo] = []
}

nonisolated struct SavedTattoo: Equatable, Codable {
    let id: UUID
    var placement: TattooPlacement
}

/// O que estava salvo. Arquivo ausente ou corrompido some do resultado: o editor abre sem ele.
nonisolated struct StoredEditor: Equatable {
    var state: EditorState?
    var artworks: [UUID: Data] = [:]
}

/// Estado e artes são salvos separados: o estado muda a cada edição, cada arte só ao ser adicionada.
protocol EditorStore {
    func load() -> StoredEditor
    func saveState(_ state: EditorState) throws
    func saveArtwork(_ png: Data, id: UUID) throws
    func deleteArtwork(id: UUID) throws
}
