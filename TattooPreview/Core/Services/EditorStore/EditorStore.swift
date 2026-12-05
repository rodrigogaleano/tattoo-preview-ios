import Foundation

/// Estado salvo do editor, exceto a arte, que vai num PNG à parte.
nonisolated struct EditorState: Equatable, Codable {
    var avatar: AvatarConfiguration
    var placement: TattooPlacement?
}

/// O que estava salvo. Arquivo ausente ou corrompido vira `nil`: o editor abre vazio.
nonisolated struct StoredEditor: Equatable {
    var state: EditorState?
    var artworkPNG: Data?
}

/// Estado e arte são salvos separados: o estado muda a cada edição, a arte só ao importar.
protocol EditorStore {
    func load() -> StoredEditor
    func saveState(_ state: EditorState) throws
    /// `nil` apaga a arte salva.
    func saveArtwork(_ png: Data?) throws
}
