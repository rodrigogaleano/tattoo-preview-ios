import PhotosUI
import RealityKit
import SwiftUI

struct EditorView: View {
    /// Ponto da tela que precisa virar um raio na cena. `ray(through:)` só existe no content
    /// do `RealityView`, então o gesto guarda o pedido e o `update` resolve.
    private enum RayRequest: Equatable {
        case tap(CGPoint)
        case doubleTap(CGPoint)
        case drag(start: CGPoint, location: CGPoint, ended: Bool)

        var points: (primary: CGPoint, start: CGPoint?) {
            switch self {
            case .tap(let point), .doubleTap(let point): (point, nil)
            case .drag(let start, let location, _): (location, start)
            }
        }
    }

    private struct SharedPlanImage {
        let image: UIImage
        let file: URL
        let planName: String
    }

    private typealias Ray = (origin: SIMD3<Float>, direction: SIMD3<Float>)

    /// O que um arraste faz, decidido onde o dedo encosta: sobre a tatuagem selecionada
    /// (e destravada) ele a move; em qualquer outro lugar gira o corpo.
    private enum DragMode {
        case tattoo
        case orbit
    }

    @Environment(\.scenePhase) private var scenePhase
    @State private var viewModel: EditorViewModel
    @State private var sceneController = AvatarSceneController()
    @State private var rayRequest: RayRequest?
    @State private var cameraOrbit = CameraOrbit()
    /// Órbita no início do gesto atual; os gestos informam valores acumulados desde ali.
    @State private var orbitBase: CameraOrbit?
    @State private var dragMode: DragMode?
    @State private var photoSelection: PhotosPickerItem?
    @State private var isPickingPhoto = false
    @State private var isImportingFile = false
    @State private var sharedImage: SharedPlanImage?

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
        .gesture(tapGesture)
        .simultaneousGesture(dragGesture)
        .simultaneousGesture(transformGesture, isEnabled: viewModel.isEditingTattoo)
        .simultaneousGesture(zoomGesture, isEnabled: !viewModel.isEditingTattoo)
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
        .sheet(isPresented: isSharing) {
            if let sharedImage {
                PlanImagePreview(image: sharedImage.image, file: sharedImage.file, planName: sharedImage.planName)
            }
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
            "Arraste a tatuagem para mover, ou fora dela para girar o corpo. Dois dedos giram e redimensionam"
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
            PlanMenu(viewModel: viewModel, onShare: shareImage)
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

    private var isSharing: Binding<Bool> {
        Binding(get: { sharedImage != nil }, set: { if !$0 { sharedImage = nil } })
    }

    /// Corpo de frente e de costas com o plano atual. Se a imagem não puder ser gerada ou gravada,
    /// não há o que o usuário fazer: o menu só não abre a prévia.
    private func shareImage() {
        let planName = viewModel.currentPlan.name
        Task {
            guard let image = try? await AvatarSnapshotRenderer.frontAndBack(
                of: sceneController.root,
                background: UIColor.systemBackground.cgColor
            ), let png = image.pngData() else { return }
            let file = URL.temporaryDirectory.appending(path: "\(planName).png")
            guard (try? png.write(to: file)) != nil else { return }
            sharedImage = SharedPlanImage(image: image, file: file, planName: planName)
        }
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

// MARK: - Gestos

extension EditorView {
    /// Sem tatuagem selecionada, todo arraste gira o corpo e não precisa de raycast. Com uma
    /// selecionada, o primeiro evento vai para a cena decidir pelo ponto inicial.
    /// O toque simples espera o duplo falhar, senão o primeiro toque do duplo selecionaria uma tatuagem.
    private var tapGesture: some Gesture {
        SpatialTapGesture(count: 2, coordinateSpace: .local)
            .onEnded { rayRequest = .doubleTap($0.location) }
            .exclusively(before: SpatialTapGesture(coordinateSpace: .local).onEnded { rayRequest = .tap($0.location) })
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .local)
            .onChanged { value in
                if dragMode == nil, !viewModel.isEditingTattoo { dragMode = .orbit }
                if dragMode == .orbit {
                    orbit(by: value.translation)
                } else {
                    rayRequest = .drag(start: value.startLocation, location: value.location, ended: false)
                }
            }
            .onEnded { value in
                if dragMode == .orbit {
                    endDrag()
                } else {
                    rayRequest = .drag(start: value.startLocation, location: value.location, ended: true)
                }
            }
    }

    private var zoomGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let base = orbitBase ?? cameraOrbit
                orbitBase = base
                setCameraOrbit(base.zoomed(by: Float(value.magnification)))
            }
            .onEnded { _ in orbitBase = nil }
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
        case .doubleTap:
            // Duplo toque no corpo aproxima daquele ponto; fora dele, volta ao corpo inteiro.
            let orbit = hit.map { cameraOrbit.focused(on: $0.position) } ?? cameraOrbit.unfocused()
            setCameraOrbit(orbit, animated: true)
        case .drag(let start, let location, let ended):
            // O raycast do ponto inicial só é preciso uma vez por arraste.
            let startUV = viewModel.isDraggingTattoo ? nil : hitTest(startRay)?.uv
            if dragMode == nil { dragMode = startsOnEditableTattoo(startUV) ? .tattoo : .orbit }
            switch dragMode {
            case .tattoo:
                if let hit {
                    viewModel.dragTattoo(from: startUV, to: hit.uv, uvUnitsPerMeter: hit.uvUnitsPerMeter)
                }
            case .orbit, nil:
                orbit(by: CGSize(width: location.x - start.x, height: location.y - start.y))
            }
            if ended { endDrag() }
        }
    }

    private func startsOnEditableTattoo(_ uv: SIMD2<Float>?) -> Bool {
        guard let uv, let tattoo = viewModel.selectedTattoo, !tattoo.isExisting else { return false }
        return tattoo.contains(uv)
    }

    private func orbit(by translation: CGSize) {
        let base = orbitBase ?? cameraOrbit
        orbitBase = base
        setCameraOrbit(base.dragged(by: [Float(translation.width), Float(translation.height)]))
    }

    private func setCameraOrbit(_ orbit: CameraOrbit, animated: Bool = false) {
        cameraOrbit = orbit
        sceneController.apply(orbit, animated: animated)
    }

    private func endDrag() {
        viewModel.endDrag()
        dragMode = nil
        orbitBase = nil
    }

    private func hitTest(_ ray: Ray?) -> MeshHit? {
        ray.flatMap { sceneController.hitTest(origin: $0.origin, direction: $0.direction) }
    }
}

#Preview {
    EditorView(viewModel: EditorViewModel(store: AppDependencies.preview.editorStore))
}
