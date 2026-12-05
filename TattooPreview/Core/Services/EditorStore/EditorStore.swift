import Foundation

/// Estado salvo do editor. As artes vão em PNGs à parte, um por tatuagem.
nonisolated struct EditorState: Equatable, Codable {
    var avatar: AvatarConfiguration
    var tattoos: [SavedTattoo] = []
}

nonisolated struct SavedTattoo: Equatable, Codable {
    let id: UUID
    var placement: TattooPlacement
    var isExisting = false
}

extension SavedTattoo {
    private enum CodingKeys: String, CodingKey {
        case id, placement, isExisting
    }

    /// Saves anteriores a `isExisting` não têm a chave: viram tatuagens novas.
    nonisolated init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        placement = try container.decode(TattooPlacement.self, forKey: .placement)
        isExisting = try container.decodeIfPresent(Bool.self, forKey: .isExisting) ?? false
    }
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
