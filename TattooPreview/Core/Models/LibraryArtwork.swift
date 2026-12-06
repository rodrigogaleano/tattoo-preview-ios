import Foundation

/// Arte guardada para posicionar depois. A tatuagem posicionada leva a sua própria cópia:
/// tirar a arte da biblioteca não a tira do corpo.
nonisolated struct LibraryArtwork: Identifiable, Equatable {
    let id: UUID
    let artwork: TattooArtwork

    init(id: UUID = UUID(), artwork: TattooArtwork) {
        self.id = id
        self.artwork = artwork
    }
}
