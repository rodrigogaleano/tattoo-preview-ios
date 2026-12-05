import SwiftUI

/// Controles que não cabem em gesto: marcar como já existente, opacidade, remover e sair do modo de edição.
struct TattooEditingPanel: View {
    @Binding var isExisting: Bool
    @Binding var opacity: Float
    var onOpacityEditingChanged: (Bool) -> Void
    var onRemove: () -> Void
    var onDone: () -> Void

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
                Spacer()
                Button("Concluir", action: onDone)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding()
        .background(.regularMaterial, in: .rect(cornerRadius: 20))
        .padding()
    }
}

#Preview {
    @Previewable @State var isExisting = false
    @Previewable @State var opacity: Float = 0.9
    TattooEditingPanel(
        isExisting: $isExisting,
        opacity: $opacity,
        onOpacityEditingChanged: { _ in },
        onRemove: {},
        onDone: {}
    )
}
