import PhotosUI
import SwiftUI

/// Artes importadas para usar quando quiser. Importa várias de uma vez, de Fotos ou Arquivos;
/// tocar numa arte fecha a biblioteca e espera um toque no corpo para posicioná-la.
struct ArtworkLibraryView: View {
    let viewModel: EditorViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var photoSelection: [PhotosPickerItem] = []
    @State private var isPickingPhotos = false
    @State private var isImportingFiles = false
    @State private var referenceSelection: PhotosPickerItem?
    @State private var isPickingReference = false
    @State private var reference: ReferencePhoto?

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Biblioteca")
                .navigationBarTitleDisplayMode(.inline)
                .photosPicker(isPresented: $isPickingReference, selection: $referenceSelection, matching: .images)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Fechar") { dismiss() }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Menu {
                            Button("Fotos", systemImage: "photo.on.rectangle") { isPickingPhotos = true }
                            Button("Arquivos", systemImage: "folder") { isImportingFiles = true }
                            Divider()
                            Button("Extrair de uma foto", systemImage: "wand.and.stars") { isPickingReference = true }
                        } label: {
                            Label("Adicionar artes", systemImage: "plus")
                        }
                    }
                }
        }
        .photosPicker(
            isPresented: $isPickingPhotos,
            selection: $photoSelection,
            maxSelectionCount: nil,
            matching: .images
        )
        .fileImporter(
            isPresented: $isImportingFiles,
            allowedContentTypes: [.image],
            allowsMultipleSelection: true,
            onCompletion: importFiles
        )
        .onChange(of: photoSelection) { _, items in
            guard !items.isEmpty else { return }
            photoSelection = []
            importPhotos(items)
        }
        // Tela cheia: a folha da biblioteca fica na metade da tela, pequena demais para enquadrar.
        .fullScreenCover(item: $reference) { reference in
            NavigationStack {
                TattooExtractionView(
                    photo: reference.image, skinColor: Color(uiColor: viewModel.avatar.skinTone.color)
                ) { image in
                    viewModel.addToLibrary(image)
                    self.reference = nil
                }
            }
        }
        .onChange(of: referenceSelection) { _, item in
            guard let item else { return }
            referenceSelection = nil
            loadReference(item)
        }
        .alert("Não foi possível abrir uma imagem", isPresented: isShowingImportError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Escolha arquivos de imagem, de preferência PNG com fundo transparente.")
        }
    }

    @ViewBuilder private var content: some View {
        if viewModel.library.isEmpty {
            ContentUnavailableView {
                Label("Nenhuma arte", systemImage: "photo.on.rectangle.angled")
            } description: {
                Text(
                    "Adicione PNGs de Fotos ou Arquivos, várias de uma vez, ou extraia uma tatuagem "
                        + "de uma foto. Depois toque numa arte para posicioná-la no corpo."
                )
            }
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 12)], spacing: 12) {
                    ForEach(viewModel.library) { item in
                        thumbnail(item)
                    }
                }
                .padding()
            }
        }
    }

    /// Fundo claro como pele: a maioria das artes é traço escuro em fundo transparente.
    private func thumbnail(_ item: LibraryArtwork) -> some View {
        Button {
            viewModel.pickFromLibrary(item.id)
            dismiss()
        } label: {
            Image(decorative: item.artwork.image, scale: 1)
                .resizable()
                .scaledToFit()
                .padding(8)
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
                .background(.white, in: .rect(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Arte")
        .accessibilityHint("Posiciona no corpo")
        .contextMenu {
            Button("Remover da biblioteca", systemImage: "trash", role: .destructive) {
                viewModel.removeFromLibrary(item.id)
            }
        }
    }

    private var isShowingImportError: Binding<Bool> {
        Binding(get: { viewModel.isShowingImportError }, set: { viewModel.isShowingImportError = $0 })
    }

    private func importPhotos(_ items: [PhotosPickerItem]) {
        Task {
            await viewModel.importArtworks(items.map { item in
                {
                    guard let data = try await item.loadTransferable(type: Data.self) else {
                        throw TattooImageError.unreadable
                    }
                    return data
                }
            })
        }
    }

    /// Foto da referência maior que a de uma arte: o enquadramento ainda vai cortar boa parte dela.
    private func loadReference(_ item: PhotosPickerItem) {
        Task {
            do {
                guard let data = try await item.loadTransferable(type: Data.self) else {
                    throw TattooImageError.unreadable
                }
                reference = ReferencePhoto(image: try TattooImageDecoder.decode(data, maxPixelSize: 2_048))
            } catch {
                viewModel.isShowingImportError = true
            }
        }
    }

    private func importFiles(_ result: Result<[URL], Error>) {
        guard let urls = try? result.get() else { return }
        Task {
            await viewModel.importArtworks(urls.map { url in
                {
                    let isScoped = url.startAccessingSecurityScopedResource()
                    defer {
                        if isScoped { url.stopAccessingSecurityScopedResource() }
                    }
                    return try Data(contentsOf: url)
                }
            })
        }
    }
}

private struct ReferencePhoto: Identifiable, Hashable {
    let id = UUID()
    let image: CGImage

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
    func hash(into hasher: inout Hasher) { hasher.combine(id) }
}

#Preview {
    ArtworkLibraryView(viewModel: EditorViewModel(
        store: AppDependencies.preview.editorStore,
        backgroundRemover: AppDependencies.preview.backgroundRemover
    ))
}
