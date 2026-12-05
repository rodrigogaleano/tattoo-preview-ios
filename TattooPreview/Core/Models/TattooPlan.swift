import Foundation

/// Uma combinação de tatuagens novas para comparar com outras.
nonisolated struct TattooPlan: Identifiable, Equatable, Codable {
    let id: UUID
    var name: String

    init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }
}
