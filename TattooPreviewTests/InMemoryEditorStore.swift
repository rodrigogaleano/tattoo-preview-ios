import CoreGraphics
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

    /// Artes de tatuagens no corpo, sem as da biblioteca.
    var tattooArtworks: [UUID: Data] {
        let library = Set(stored.state?.library ?? [])
        return stored.artworks.filter { !library.contains($0.key) }
    }

    func load() -> StoredEditor {
        stored
    }

    func saveState(_ state: EditorState) throws {
        if failsOnSave { throw SaveFailure() }
        stored.state = state
    }

    func saveArtwork(_ png: Data, id: UUID) throws {
        if failsOnSave { throw SaveFailure() }
        stored.artworks[id] = png
    }

    func deleteArtwork(id: UUID) throws {
        if failsOnSave { throw SaveFailure() }
        stored.artworks[id] = nil
    }
}

/// Devolve a arte como veio: os testes do editor não dependem do Vision.
struct KeepBackground: ArtworkBackgroundRemover {
    func removingBackground(from image: CGImage) async -> CGImage {
        image
    }
}

/// Troca qualquer arte por uma imagem fixa, para ver que a importação usa o recorte.
struct ReplaceBackground: ArtworkBackgroundRemover {
    let result: CGImage

    func removingBackground(from image: CGImage) async -> CGImage {
        result
    }
}
