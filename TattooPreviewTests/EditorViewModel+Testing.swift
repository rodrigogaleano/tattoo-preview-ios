import Foundation
@testable import TattooPreview

extension EditorViewModel {
    /// Importa uma arte para a biblioteca e já a escolhe para posicionar, como o usuário faria.
    func importAndPick(_ load: @escaping () async throws -> Data) async {
        let count = library.count
        await importArtworks([load])
        if library.count > count, let id = library.last?.id { pickFromLibrary(id) }
    }
}
