import Foundation

/// Estado salvo do editor. As artes vão em PNGs à parte, um por tatuagem e um por arte da biblioteca.
nonisolated struct EditorState: Equatable, Codable {
    var avatar: AvatarConfiguration
    var tattoos: [SavedTattoo] = []
    var plans: [TattooPlan] = []
    var currentPlanID: UUID?
    /// Artes da biblioteca, na ordem em que foram importadas.
    var library: [UUID] = []
    /// @ do estúdio para a marca nas imagens exportadas, sem o "@". Vazio é sem marca.
    var studioHandle = ""
}

extension EditorState {
    private enum CodingKeys: String, CodingKey {
        case avatar, tattoos, plans, currentPlanID, library, studioHandle
    }

    /// Saves anteriores aos planos não têm `plans`: o editor cria o primeiro ao abrir.
    /// Os anteriores à biblioteca não têm `library`: ela começa vazia. Sem `studioHandle`, sem marca.
    nonisolated init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        avatar = try container.decode(AvatarConfiguration.self, forKey: .avatar)
        tattoos = try container.decodeIfPresent([SavedTattoo].self, forKey: .tattoos) ?? []
        plans = try container.decodeIfPresent([TattooPlan].self, forKey: .plans) ?? []
        currentPlanID = try container.decodeIfPresent(UUID.self, forKey: .currentPlanID)
        library = try container.decodeIfPresent([UUID].self, forKey: .library) ?? []
        studioHandle = try container.decodeIfPresent(String.self, forKey: .studioHandle) ?? ""
    }
}

nonisolated struct SavedTattoo: Equatable, Codable {
    let id: UUID
    var placement: TattooPlacement
    var isExisting = false
    var planID: UUID?
}

extension SavedTattoo {
    private enum CodingKeys: String, CodingKey {
        case id, placement, isExisting, planID
    }

    /// Saves anteriores a `isExisting` não têm a chave: viram tatuagens novas.
    nonisolated init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        placement = try container.decode(TattooPlacement.self, forKey: .placement)
        isExisting = try container.decodeIfPresent(Bool.self, forKey: .isExisting) ?? false
        planID = try container.decodeIfPresent(UUID.self, forKey: .planID)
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
