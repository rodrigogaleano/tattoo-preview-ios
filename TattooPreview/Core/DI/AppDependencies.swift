import Foundation

struct AppDependencies {
    let editorStore: any EditorStore

    static let live = AppDependencies(editorStore: FileEditorStore.applicationSupport())

    /// Previews salvam numa pasta temporária, longe do estado real do app.
    static let preview = AppDependencies(
        editorStore: FileEditorStore(directory: .temporaryDirectory.appending(path: "EditorPreview"))
    )
}
