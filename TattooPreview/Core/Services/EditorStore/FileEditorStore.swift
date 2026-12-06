import Foundation

/// JSON do estado e um PNG por arte numa pasta própria (Application Support no app).
struct FileEditorStore: EditorStore {
    private let directory: URL

    init(directory: URL) {
        self.directory = directory
    }

    static func applicationSupport() -> FileEditorStore {
        FileEditorStore(directory: .applicationSupportDirectory.appending(path: "Editor", directoryHint: .isDirectory))
    }

    private var stateURL: URL {
        directory.appending(path: "state.json")
    }

    private var artworksDirectory: URL {
        directory.appending(path: "Artworks", directoryHint: .isDirectory)
    }

    private func artworkURL(id: UUID) -> URL {
        artworksDirectory.appending(path: "\(id.uuidString).png")
    }

    func load() -> StoredEditor {
        let state = (try? Data(contentsOf: stateURL)).flatMap { try? JSONDecoder().decode(EditorState.self, from: $0) }
        var artworks: [UUID: Data] = [:]
        let ids = (state?.tattoos.map(\.id) ?? []) + (state?.library ?? [])
        for id in ids {
            artworks[id] = try? Data(contentsOf: artworkURL(id: id))
        }
        return StoredEditor(state: state, artworks: artworks)
    }

    func saveState(_ state: EditorState) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(state).write(to: stateURL, options: .atomic)
    }

    func saveArtwork(_ png: Data, id: UUID) throws {
        try FileManager.default.createDirectory(at: artworksDirectory, withIntermediateDirectories: true)
        try png.write(to: artworkURL(id: id), options: .atomic)
    }

    /// Arte que já não existe não é erro.
    func deleteArtwork(id: UUID) throws {
        do {
            try FileManager.default.removeItem(at: artworkURL(id: id))
        } catch CocoaError.fileNoSuchFile {
            return
        }
    }
}
