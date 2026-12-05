import PhotosUI
import RealityKit
import SwiftUI

struct EditorView: View {
    /// Ponto da tela que precisa virar um raio na cena. `ray(through:)` só existe no content
    /// do `RealityView`, então o gesto guarda o pedido e o `update` resolve.
    private enum RayRequest: Equatable {
        case tap(CGPoint)
        case drag(start: CGPoint, location: CGPoint, ended: Bool)

        var points: (primary: CGPoint, start: CGPoint?) {
            switch self {
            case .tap(let point): (point, nil)
            case .drag(let start, let location, _): (location, start)
            }
        }
    }

    private typealias Ray = (origin: SIMD3<Float>, direction: SIMD3<Float>)

    @Environment(\.scenePhase) private var scenePhase
    @State private var viewModel: EditorViewModel
    @State private var sceneController = AvatarSceneController()
    @State private var rayRequest: RayRequest?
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
            guard let request = rayRequest else { return }
            let points = request.points
            let ray = content.ray(through: points.primary, in: .local, to: .scene)
            let startRay = points.start.flatMap { content.ray(through: $0, in: .local, to: .scene) }
            Task { @MainActor in
                // Um pedido novo pode ter chegado enquanto este esperava: não apagar aquele.
                if rayRequest == request { rayRequest = nil }
                handle(request, ray: ray, startRay: startRay)
            }
        }
        .realityViewCameraControls(viewModel.isEditingTattoo ? .none : .orbit)
        .gesture(SpatialTapGesture(coordinateSpace: .local).onEnded { rayRequest = .tap($0.location) })
        .simultaneousGesture(dragGesture, isEnabled: viewModel.isEditingTattoo)
        .simultaneousGesture(transformGesture, isEnabled: viewModel.isEditingTattoo)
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
            if let hint {
                Text(hint)
                    .font(.callout)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .background(.regularMaterial, in: .capsule)
                    .padding()
            }
        }
        .overlay(alignment: .bottom) {
            if viewModel.avatarState == .loaded {
                if viewModel.isEditingTattoo {
                    TattooEditingPanel(
                        isExisting: $viewModel.isSelectedTattooExisting,
                        opacity: $viewModel.tattooOpacity,
                        onOpacityEditingChanged: viewModel.opacityEditingChanged,
                        onRemove: viewModel.removeSelectedTattoo,
                        onDone: viewModel.endEditing
                    )
                } else if viewModel.isAwaitingPlacement {
                    Button("Cancelar", role: .cancel, action: viewModel.cancelPendingTattoo)
                        .buttonStyle(.bordered)
                        .padding()
                } else {
                    toolbar
                }
            }
        }
        .sheet(isPresented: $viewModel.isAdjustingAvatar, onDismiss: viewModel.saveState) {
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
                applyTattoos()
                viewModel.avatarDidLoad()
            } catch {
                viewModel.avatarDidFail()
            }
        }
        .onChange(of: viewModel.avatar) { _, avatar in
            sceneController.apply(avatar)
        }
        .onChange(of: scenePhase) { _, phase in
            // O app pode ser encerrado em background sem aviso: salvar antes.
            if phase == .background { viewModel.saveState() }
        }
        .onChange(of: viewModel.tattoos) { applyTattoos() }
        .onChange(of: viewModel.selectedTattooID) { applyTattoos() }
        .onChange(of: viewModel.isInteracting) { applyTattoos() }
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

    private var hint: String? {
        if viewModel.isAwaitingPlacement {
            "Toque no corpo para posicionar a tatuagem"
        } else if viewModel.isSelectedTattooExisting {
            "Tatuagem que você já tem: fica travada no corpo"
        } else if viewModel.isEditingTattoo {
            "Arraste para mover, use dois dedos para girar e redimensionar"
        } else {
            nil
        }
    }

    private var toolbar: some View {
        HStack {
            Button("Corpo", systemImage: "figure") {
                viewModel.isAdjustingAvatar = true
            }
            // Nome longo de plano é o que encolhe, não os outros botões.
            PlanMenu(viewModel: viewModel)
                .layoutPriority(-1)
            Menu {
                Button("Fotos", systemImage: "photo.on.rectangle") { isPickingPhoto = true }
                Button("Arquivos", systemImage: "folder") { isImportingFile = true }
            } label: {
                Label("Tatuagem", systemImage: "plus")
            }
            .accessibilityLabel("Adicionar tatuagem")
        }
        .buttonStyle(.bordered)
        .padding()
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { rayRequest = .drag(start: $0.startLocation, location: $0.location, ended: false) }
            .onEnded { rayRequest = .drag(start: $0.startLocation, location: $0.location, ended: true) }
    }

    private var transformGesture: some Gesture {
        MagnifyGesture()
            .simultaneously(with: RotateGesture())
            .onChanged { value in
                viewModel.transformTattoo(
                    magnification: Float(value.first?.magnification ?? 1),
                    rotation: Float(value.second?.rotation.radians ?? 0)
                )
            }
            .onEnded { _ in viewModel.endTransform() }
    }

    private func handle(_ request: RayRequest, ray: Ray?, startRay: Ray?) {
        let hit = hitTest(ray)
        switch request {
        case .tap:
            if let hit {
                viewModel.tapBody(at: hit.uv, uvUnitsPerMeter: hit.uvUnitsPerMeter)
            } else {
                viewModel.tapOutsideBody()
            }
        case .drag(_, _, let ended):
            if let hit {
                // O raycast do ponto inicial só é preciso uma vez por arraste.
                let start = viewModel.isDraggingTattoo ? nil : hitTest(startRay)?.uv
                viewModel.dragTattoo(from: start, to: hit.uv, uvUnitsPerMeter: hit.uvUnitsPerMeter)
            }
            if ended { viewModel.endDrag() }
        }
    }

    private func hitTest(_ ray: Ray?) -> MeshHit? {
        ray.flatMap { sceneController.hitTest(origin: $0.origin, direction: $0.direction) }
    }

    /// Uma falha de textura não tem o que o usuário fazer: a cena só fica sem o desenho novo.
    private func applyTattoos() {
        try? sceneController.applyTattoos(
            viewModel.tattoos,
            highlighting: viewModel.selectedTattooID,
            quality: viewModel.isInteracting ? .preview : .full
        )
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
    EditorView(viewModel: EditorViewModel(store: AppDependencies.preview.editorStore))
}
