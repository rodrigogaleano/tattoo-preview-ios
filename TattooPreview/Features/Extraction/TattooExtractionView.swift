import SwiftUI

/// Tela para tirar a tatuagem de uma foto de referência e guardar na biblioteca.
struct TattooExtractionView: View {
    @State private var viewModel: TattooExtractionViewModel
    @Environment(\.dismiss) private var dismiss
    /// Tom da pele do avatar, para a prévia mostrar a arte como ela vai ficar no corpo.
    let skinColor: Color
    let onAdd: (CGImage) -> Void

    init(photo: CGImage, skinColor: Color, onAdd: @escaping (CGImage) -> Void) {
        _viewModel = State(initialValue: TattooExtractionViewModel(photo: photo))
        self.skinColor = skinColor
        self.onAdd = onAdd
    }

    var body: some View {
        Group {
            switch viewModel.step {
            case .framing: framing
            case .adjusting: adjusting
            }
        }
        .background(Color(uiColor: .systemBackground))
        .navigationTitle("Extrair tatuagem")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbar }
        .task(id: viewModel.settings) {
            guard viewModel.step == .adjusting else { return }
            try? await Task.sleep(for: .milliseconds(150))
            guard !Task.isCancelled else { return }
            await viewModel.extract()
        }
    }

    @ToolbarContentBuilder private var toolbar: some ToolbarContent {
        switch viewModel.step {
        case .framing:
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancelar") { dismiss() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Extrair") { Task { await viewModel.confirmFraming() } }
            }
        case .adjusting:
            ToolbarItem(placement: .cancellationAction) {
                Button("Enquadrar", systemImage: "chevron.backward") { viewModel.backToFraming() }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Adicionar") {
                    if let result = viewModel.result { onAdd(result) }
                }
                .disabled(viewModel.result == nil || viewModel.isProcessing)
            }
        }
    }

    private var framing: some View {
        VStack(spacing: 16) {
            QuadEditor(image: viewModel.photo, quad: $viewModel.quad)
                .padding(.horizontal)
            Label {
                Text(
                    "Arraste os cantos até a borda da tatuagem; isso também endireita foto tirada de lado. "
                        + "Funciona melhor com foto de frente, bem iluminada e traço escuro. Tatuagens "
                        + "coloridas, áreas grandes pintadas, pelos e reflexos costumam sair com falhas: "
                        + "use o resultado como ponto de partida, não como a arte original."
                )
            } icon: {
                Image(systemName: "info.circle")
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .padding(.horizontal)
        }
        .padding(.vertical)
    }

    private var adjusting: some View {
        Form {
            Section {
                preview
                    .listRowInsets(EdgeInsets())
            } footer: {
                if viewModel.foundNoInk {
                    Text("Nenhum traço encontrado. Diminua a limpeza ou volte e enquadre de novo.")
                } else {
                    Text("Se o traço sair com buracos, aumente a espessura. Se sobrar pele, aumente a limpeza.")
                }
            }
            Section {
                LabeledContent("Limpeza") {
                    Slider(value: $viewModel.settings.cleanup, in: TattooInkExtractor.Settings.cleanupRange)
                }
                LabeledContent("Espessura do traço") {
                    Slider(value: $viewModel.settings.strokeWidth, in: TattooInkExtractor.Settings.strokeWidthRange)
                }
            }
        }
    }

    /// A arte em multiply sobre a cor da pele, como no corpo.
    private var preview: some View {
        ZStack {
            skinColor
            if let result = viewModel.result {
                Image(decorative: result, scale: 1)
                    .resizable()
                    .scaledToFit()
                    .blendMode(.multiply)
                    .padding(24)
            }
            if viewModel.isProcessing {
                ProgressView()
            }
        }
        .frame(height: 320)
    }
}

/// Foto com quatro cantos arrastáveis. Escurece o que fica fora do quadrilátero.
private struct QuadEditor: View {
    let image: CGImage
    @Binding var quad: TattooInkExtractor.Quad

    var body: some View {
        GeometryReader { proxy in
            let frame = fittedFrame(in: proxy.size)
            ZStack(alignment: .topLeading) {
                Image(decorative: image, scale: 1)
                    .resizable()
                    .frame(width: frame.width, height: frame.height)
                    .offset(x: frame.minX, y: frame.minY)
                outline(in: frame)
                handle(\.topLeft, in: frame)
                handle(\.topRight, in: frame)
                handle(\.bottomRight, in: frame)
                handle(\.bottomLeft, in: frame)
            }
            .coordinateSpace(.named(Self.space))
        }
    }

    private static let space = "quad"

    private var corners: [KeyPath<TattooInkExtractor.Quad, CGPoint>] {
        [\.topLeft, \.topRight, \.bottomRight, \.bottomLeft]
    }

    private func outline(in frame: CGRect) -> some View {
        let points = corners.map { position(of: quad[keyPath: $0], in: frame) }
        let shape = Path { path in path.addLines(points + [points[0]]) }
        return ZStack {
            Path { path in
                path.addRect(frame)
                path.addPath(shape)
            }
            .fill(.black.opacity(0.5), style: FillStyle(eoFill: true))
            shape.stroke(.white, lineWidth: 2)
        }
        .allowsHitTesting(false)
    }

    private func handle(_ corner: WritableKeyPath<TattooInkExtractor.Quad, CGPoint>, in frame: CGRect) -> some View {
        Circle()
            .fill(.white)
            .stroke(.tint, lineWidth: 3)
            .frame(width: 28, height: 28)
            .contentShape(.rect.inset(by: -12))
            .position(position(of: quad[keyPath: corner], in: frame))
            .gesture(DragGesture(coordinateSpace: .named(Self.space)).onChanged { value in
                quad[keyPath: corner] = CGPoint(
                    x: min(max((value.location.x - frame.minX) / frame.width, 0), 1),
                    y: min(max((value.location.y - frame.minY) / frame.height, 0), 1)
                )
            })
            .accessibilityLabel("Canto da tatuagem")
    }

    private func position(of point: CGPoint, in frame: CGRect) -> CGPoint {
        CGPoint(x: frame.minX + point.x * frame.width, y: frame.minY + point.y * frame.height)
    }

    private func fittedFrame(in size: CGSize) -> CGRect {
        let imageSize = CGSize(width: image.width, height: image.height)
        let scale = min(size.width / imageSize.width, size.height / imageSize.height)
        let fitted = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(
            x: (size.width - fitted.width) / 2, y: (size.height - fitted.height) / 2,
            width: fitted.width, height: fitted.height
        )
    }
}
