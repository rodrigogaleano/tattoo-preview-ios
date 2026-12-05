import SwiftUI

/// Controles que não cabem em gesto: opacidade e sair do modo de edição.
struct TattooEditingPanel: View {
    @Binding var opacity: Float
    var onOpacityEditingChanged: (Bool) -> Void
    var onDone: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "circle.lefthalf.filled")
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Slider(value: $opacity, in: TattooPlacement.opacityRange, onEditingChanged: onOpacityEditingChanged) {
                    Text("Opacidade")
                }
            }
            Button("Concluir", action: onDone)
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity)
        }
        .padding()
        .background(.regularMaterial, in: .rect(cornerRadius: 20))
        .padding()
    }
}

#Preview {
    @Previewable @State var opacity: Float = 0.9
    TattooEditingPanel(opacity: $opacity, onOpacityEditingChanged: { _ in }, onDone: {})
}
