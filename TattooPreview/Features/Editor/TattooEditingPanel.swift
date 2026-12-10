import SwiftUI

/// Controles que não cabem em gesto: marcar como já existente, opacidade, tamanho em cm, remover
/// e sair do modo de edição.
struct TattooEditingPanel: View {
    @Binding var isExisting: Bool
    @Binding var opacity: Float
    /// Largura × altura em cm.
    var size: SIMD2<Float>?
    var onSetWidth: (Float) -> Void
    var onOpacityEditingChanged: (Bool) -> Void
    var onRemove: () -> Void
    var onShare: () -> Void
    var onDone: () -> Void

    @State private var isEnteringWidth = false
    @State private var widthText = ""

    var body: some View {
        VStack(spacing: 12) {
            Toggle("Já tenho esta tatuagem", systemImage: "lock", isOn: $isExisting)
            HStack {
                Image(systemName: "circle.lefthalf.filled")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Slider(value: $opacity, in: TattooPlacement.opacityRange, onEditingChanged: onOpacityEditingChanged) {
                    Text("Opacidade")
                }
            }
            .disabled(isExisting)
            HStack {
                Button("Remover tatuagem", systemImage: "trash", role: .destructive, action: onRemove)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                    .disabled(isExisting)
                if let size {
                    Button {
                        widthText = Self.centimeters(size.x)
                        isEnteringWidth = true
                    } label: {
                        Label("\(Self.centimeters(size.x)) × \(Self.centimeters(size.y)) cm", systemImage: "ruler")
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .buttonStyle(.bordered)
                    .disabled(isExisting)
                    .accessibilityHint("Define a largura em centímetros")
                }
                Spacer()
                Button("Divulgar", systemImage: "square.and.arrow.up", action: onShare)
                    .labelStyle(.iconOnly)
                    .buttonStyle(.bordered)
                Button("Concluir", action: onDone)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .background(.regularMaterial, in: .rect(cornerRadius: 20))
        .padding()
        .alert("Largura da tatuagem", isPresented: $isEnteringWidth) {
            TextField("Largura em cm", text: $widthText)
                .keyboardType(.decimalPad)
            Button("Cancelar", role: .cancel) {}
            Button("OK") {
                if let width = Self.parseCentimeters(widthText) { onSetWidth(width) }
            }
        } message: {
            Text("Em centímetros, no corpo com a altura do avatar. A altura acompanha a proporção da arte.")
        }
    }

    private static func centimeters(_ value: Float) -> String {
        value.formatted(.number.precision(.fractionLength(0...1)))
    }

    /// Aceita vírgula ou ponto, para não depender do teclado do idioma.
    static func parseCentimeters(_ text: String) -> Float? {
        Float(text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: "."))
    }
}

#Preview {
    @Previewable @State var isExisting = false
    @Previewable @State var opacity: Float = 0.9
    TattooEditingPanel(
        isExisting: $isExisting,
        opacity: $opacity,
        size: [8, 5.5],
        onSetWidth: { _ in },
        onOpacityEditingChanged: { _ in },
        onRemove: {},
        onShare: {},
        onDone: {}
    )
}
