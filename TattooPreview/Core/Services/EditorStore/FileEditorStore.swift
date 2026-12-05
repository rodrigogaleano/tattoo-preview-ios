import Foundation

/// JSON do estado e PNG da arte numa pasta própria (Application Support no app).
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

    private var artworkURL: URL {
        directory.appending(path: "artwork.png")
    }

    func load() -> StoredEditor {
        let state = (try? Data(contentsOf: stateURL)).flatMap { try? JSONDecoder().decode(EditorState.self, from: $0) }
        return StoredEditor(state: state, artworkPNG: try? Data(contentsOf: artworkURL))
    }

    func saveState(_ state: EditorState) throws {
        try write(try JSONEncoder().encode(state), to: stateURL)
    }

    func saveArtwork(_ png: Data?) throws {
        guard let png else {
            if FileManager.default.fileExists(atPath: artworkURL.path()) {
                try FileManager.default.removeItem(at: artworkURL)
            }
            return
        }
        try write(png, to: artworkURL)
    }

    private func write(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try data.write(to: url, options: .atomic)
    }
}
