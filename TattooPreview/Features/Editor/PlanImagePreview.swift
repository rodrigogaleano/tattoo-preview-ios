import SwiftUI

/// Mostra a imagem gerada do plano antes de compartilhar. Compartilha um arquivo PNG
/// com o nome do plano, que chega com nome legível em Arquivos, AirDrop e mensagens.
struct PlanImagePreview: View {
    let image: UIImage
    let file: URL
    let planName: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .accessibilityLabel("\(planName), de frente e de costas")
                .padding()
                .navigationTitle(planName)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Fechar") { dismiss() }
                    }
                    ToolbarItem(placement: .primaryAction) {
                        ShareLink(item: file, preview: SharePreview(planName, image: Image(uiImage: image)))
                    }
                }
        }
    }
}

#Preview {
    PlanImagePreview(
        image: UIImage(systemName: "figure.stand") ?? UIImage(),
        file: URL(filePath: "/tmp/Plano A.png"),
        planName: "Plano A"
    )
}
