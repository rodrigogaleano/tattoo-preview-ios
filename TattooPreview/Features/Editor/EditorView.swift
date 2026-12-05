import PhotosUI
import RealityKit
import SwiftUI

struct EditorView: View {
    @State private var viewModel: EditorViewModel
    @State private var sceneController = AvatarSceneController()
    @State private var pendingTap: CGPoint?
    @State private var photoSelection: PhotosPickerItem?
    @State private var isPickingPhoto = false
    @State private var isImportingFile = false

    init(viewModel: EditorViewModel) {
        _viewModel = State(wrappedValue: viewModel)
    }

    var body: some View {
        RealityView { content in
            content.camera = .virtual
            content.add(sceneController.root)
        } update: { content in
            // `ray(through:)` só existe no content, então o toque é resolvido aqui.
            guard let point = pendingTap else { return }
            let ray = content.ray(through: point, in: .local, to: .scene)
            Task { @MainActor in
                pendingTap = nil
                if let ray {
                    handleTap(origin: ray.origin, direction: ray.direction)
                }
            }
        }
        .realityViewCameraControls(.orbit)
        .gesture(
            SpatialTapGesture(coordinateSpace: .local).onEnded { pendingTap = $0.location },
            isEnabled: viewModel.artwork != nil
        )
        .background(Color(.systemBackground))
        .overlay {
            switch viewModel.avatarState {
            case .loading:
                ProgressView()
            case .failed:
                ContentUnavailableView("Avatar indisponível", systemImage: "figure.stand")
            case .loaded:
                EmptyView()
            }
        }
        .overlay(alignment: .top) {
            if viewModel.isAwaitingPlacement {
                Text("Toque no corpo para posicionar a tatuagem")
                    .font(.callout)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: .capsule)
                    .padding()
            }
        }
        .overlay(alignment: .bottom) {
            if viewModel.avatarState == .loaded {
                toolbar
            }
        }
        .sheet(isPresented: $viewModel.isAdjustingAvatar) {
            AvatarAdjustmentsView(avatar: $viewModel.avatar)
                .presentationDetents([.medium])
                .presentationBackgroundInteraction(.enabled)
        }
        .photosPicker(isPresented: $isPickingPhoto, selection: $photoSelection, matching: .images)
        .fileImporter(isPresented: $isImportingFile, allowedContentTypes: [.image]) { result in
            importFile(result)
        }
        .alert("Não foi possível abrir a imagem", isPresented: $viewModel.isShowingImportError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Escolha um arquivo de imagem, de preferência PNG com fundo transparente.")
        }
        .task {
            do {
                try await sceneController.loadAvatar()
                sceneController.apply(viewModel.avatar)
                viewModel.avatarDidLoad()
            } catch {
                viewModel.avatarDidFail()
            }
        }
        .onChange(of: viewModel.avatar) { _, avatar in
            sceneController.apply(avatar)
        }
        .onChange(of: viewModel.artwork) { applyTattoo() }
        .onChange(of: viewModel.placement) { applyTattoo() }
        .onChange(of: photoSelection) { _, item in
            guard let item else { return }
            photoSelection = nil
            Task {
                await viewModel.importTattoo {
                    guard let data = try await item.loadTransferable(type: Data.self) else {
                        throw TattooImageError.unreadable
                    }
                    return data
                }
            }
        }
    }

    private var toolbar: some View {
        HStack {
            Button("Corpo", systemImage: "figure") {
                viewModel.isAdjustingAvatar = true
            }
            Menu {
                Button("Fotos", systemImage: "photo.on.rectangle") { isPickingPhoto = true }
                Button("Arquivos", systemImage: "folder") { isImportingFile = true }
            } label: {
                Label("Tatuagem", systemImage: "square.and.arrow.down")
            }
            .accessibilityLabel(viewModel.artwork == nil ? "Importar tatuagem" : "Trocar tatuagem")
            Button("Remover tatuagem", systemImage: "trash", action: viewModel.removeTattoo)
                .labelStyle(.iconOnly)
                .disabled(viewModel.artwork == nil)
        }
        .buttonStyle(.bordered)
        .padding()
    }

    private func handleTap(origin: SIMD3<Float>, direction: SIMD3<Float>) {
        guard let hit = sceneController.hitTest(origin: origin, direction: direction) else { return }
        viewModel.placeTattoo(at: hit.uv, uvUnitsPerMeter: hit.uvUnitsPerMeter)
    }

    private func applyTattoo() {
        do {
            try sceneController.applyTattoo(viewModel.artwork?.image, placement: viewModel.placement)
        } catch {
            viewModel.removeTattoo()
            viewModel.isShowingImportError = true
        }
    }

    private func importFile(_ result: Result<URL, Error>) {
        Task {
            await viewModel.importTattoo {
                let url = try result.get()
                let isScoped = url.startAccessingSecurityScopedResource()
                defer {
                    if isScoped { url.stopAccessingSecurityScopedResource() }
                }
                return try Data(contentsOf: url)
            }
        }
    }
}

#Preview {
    EditorView(viewModel: EditorViewModel())
}
