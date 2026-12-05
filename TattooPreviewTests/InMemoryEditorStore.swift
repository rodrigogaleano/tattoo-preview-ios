import Foundation
@testable import TattooPreview

/// Guarda o que seria salvo em disco, para os testes não tocarem no estado real do app.
final class InMemoryEditorStore: EditorStore {
    var stored: StoredEditor
    var failsOnSave = false

    private struct SaveFailure: Error {}

    init(_ stored: StoredEditor = StoredEditor()) {
        self.stored = stored
    }

    func load() -> StoredEditor {
        stored
    }

    func saveState(_ state: EditorState) throws {
        if failsOnSave { throw SaveFailure() }
        stored.state = state
    }

    func saveArtwork(_ png: Data?) throws {
        if failsOnSave { throw SaveFailure() }
        stored.artworkPNG = png
    }
}
