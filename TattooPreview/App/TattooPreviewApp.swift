//
//  TattooPreviewApp.swift
//  TattooPreview
//
//  Created by Rodrigo Galeano on 06/10/26.
//

import SwiftUI

@main
struct TattooPreviewApp: App {
    private let dependencies = AppDependencies.live

    var body: some Scene {
        WindowGroup {
            EditorView(viewModel: EditorViewModel(
                store: dependencies.editorStore,
                backgroundRemover: dependencies.backgroundRemover
            ))
                .environment(\.appDependencies, dependencies)
        }
    }
}
