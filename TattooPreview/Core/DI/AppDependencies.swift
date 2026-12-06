import Foundation

struct AppDependencies {
    let editorStore: any EditorStore
    let backgroundRemover: any ArtworkBackgroundRemover

    static let live = AppDependencies(
        editorStore: FileEditorStore.applicationSupport(),
        backgroundRemover: VisionBackgroundRemover()
    )

    /// Previews salvam numa pasta temporária, longe do estado real do app.
    static let preview = AppDependencies(
        editorStore: FileEditorStore(directory: .temporaryDirectory.appending(path: "EditorPreview")),
        backgroundRemover: VisionBackgroundRemover()
    )
}
