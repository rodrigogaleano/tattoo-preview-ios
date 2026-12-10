import PhotosUI
import SwiftUI

/// Imagem do avatar para divulgação (Stories, feed): vista, formato, fundo e @ do estúdio.
/// O avatar só é renderizado de novo quando vista ou formato mudam.
struct ExportView: View {
    /// Fotos do avatar para a vista, no formato pedido, com fundo transparente.
    typealias Render = (ExportAngle, ExportFormat) async throws -> [CGImage]

    private struct Exported {
        let image: UIImage
        let file: URL
    }

    @State private var viewModel: ExportViewModel
    @State private var views: [CGImage] = []
    @State private var exported: Exported?
    @State private var isRendering = true
    @State private var photoSelection: PhotosPickerItem?
    @Environment(\.dismiss) private var dismiss
    private let render: Render
    private let onFinish: (String) -> Void

    /// `onFinish` recebe o @ digitado, para guardar para a próxima vez.
    init(viewModel: ExportViewModel, render: @escaping Render, onFinish: @escaping (String) -> Void) {
        _viewModel = State(wrappedValue: viewModel)
        self.render = render
        self.onFinish = onFinish
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                preview
                    .frame(maxHeight: .infinity)
                    .padding()
                options
                    .frame(height: 300)
            }
            .navigationTitle("Divulgar")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Fechar") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    if let exported, !isRendering {
                        ShareLink(
                            item: exported.file,
                            preview: SharePreview(viewModel.planName, image: Image(uiImage: exported.image))
                        )
                    }
                }
            }
        }
        .task(id: viewModel.renderRequest) { await renderViews() }
        .onChange(of: viewModel.background) { compose() }
        .onChange(of: viewModel.watermark) { compose() }
        .onChange(of: photoSelection) { _, item in loadPhoto(item) }
        .onDisappear { onFinish(viewModel.normalizedHandle) }
        .alert("Não foi possível abrir a foto", isPresented: $viewModel.isShowingPhotoError) {
            Button("OK", role: .cancel) {}
        }
    }

    private var preview: some View {
        ZStack {
            if let exported {
                Image(uiImage: exported.image)
                    .resizable()
                    .scaledToFit()
                    .background(Color(.secondarySystemBackground))
                    .clipShape(.rect(cornerRadius: 12))
                    .accessibilityLabel("Prévia: \(viewModel.angle.name)")
            }
            if isRendering {
                ProgressView()
            }
        }
    }

    private var options: some View {
        Form {
            Picker("Vista", selection: $viewModel.angle) {
                ForEach(viewModel.angles, id: \.self) { angle in
                    Text(angle.name).tag(angle)
                }
            }
            Picker("Formato", selection: $viewModel.format) {
                ForEach(ExportFormat.allCases, id: \.self) { format in
                    Text(format.name).tag(format)
                }
            }
            .pickerStyle(.segmented)
            Section("Fundo") {
                Picker("Fundo", selection: $viewModel.backgroundStyle) {
                    ForEach(ExportBackgroundStyle.allCases, id: \.self) { style in
                        Text(style.name).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                backgroundControls
            }
            Section {
                TextField("@ do estúdio", text: $viewModel.handle)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
            } footer: {
                Text("Aparece embaixo da imagem. Deixe vazio para sair sem marca.")
            }
        }
    }

    @ViewBuilder
    private var backgroundControls: some View {
        switch viewModel.backgroundStyle {
        case .color:
            ColorPicker("Cor", selection: $viewModel.color, supportsOpacity: false)
        case .gradient:
            ColorPicker("Em cima", selection: $viewModel.gradientTop, supportsOpacity: false)
            ColorPicker("Embaixo", selection: $viewModel.gradientBottom, supportsOpacity: false)
        case .photo:
            PhotosPicker(
                viewModel.photo == nil ? "Escolher foto" : "Trocar foto",
                selection: $photoSelection,
                matching: .images
            )
        case .transparent:
            Text("Para montar por cima de outra imagem. O arquivo sai em PNG com transparência.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    /// Falha de renderização deixa a prévia anterior: não há o que o usuário fazer além de trocar a vista.
    private func renderViews() async {
        isRendering = true
        defer { isRendering = false }
        guard let rendered = try? await render(viewModel.angle, viewModel.format), !Task.isCancelled else { return }
        views = rendered
        compose()
    }

    private func compose() {
        guard !views.isEmpty else { return }
        let image = ExportComposer.compose(
            views, format: viewModel.format, background: viewModel.background, watermark: viewModel.watermark,
            labels: viewModel.labels
        )
        guard let png = image.pngData() else { return }
        let file = URL.temporaryDirectory.appending(path: viewModel.fileName)
        guard (try? png.write(to: file)) != nil else { return }
        exported = Exported(image: image, file: file)
    }

    private func loadPhoto(_ item: PhotosPickerItem?) {
        guard let item else { return }
        Task {
            guard let data = try? await item.loadTransferable(type: Data.self) else {
                viewModel.isShowingPhotoError = true
                return
            }
            viewModel.setPhoto(data)
        }
    }
}
