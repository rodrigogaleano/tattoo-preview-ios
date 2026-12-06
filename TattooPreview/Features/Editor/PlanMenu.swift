import SwiftUI

/// Troca o plano mostrado no corpo e gerencia os planos. Plano novo ou duplicado já abre
/// pedindo um nome, com o nome padrão preenchido. Compartilhar gera a imagem do corpo com o plano atual.
struct PlanMenu: View {
    let viewModel: EditorViewModel
    var onShare: () -> Void
    @State private var renamingPlanID: UUID?
    @State private var planName = ""
    @State private var isConfirmingRemoval = false

    var body: some View {
        Menu {
            Picker("Plano", selection: currentPlanID) {
                ForEach(viewModel.plans) { plan in
                    Text(plan.name).tag(plan.id)
                }
            }
            Divider()
            Button("Novo plano", systemImage: "plus") {
                viewModel.addPlan()
                startRenaming()
            }
            Button("Duplicar plano", systemImage: "plus.square.on.square") {
                viewModel.duplicateCurrentPlan()
                startRenaming()
            }
            Button("Renomear", systemImage: "pencil", action: startRenaming)
            Button("Compartilhar imagem", systemImage: "square.and.arrow.up", action: onShare)
            Button("Apagar plano", systemImage: "trash", role: .destructive) {
                isConfirmingRemoval = true
            }
            .disabled(!viewModel.canRemovePlan)
        } label: {
            Label(viewModel.currentPlan.name, systemImage: "square.stack")
                .lineLimit(1)
        }
        .alert("Nome do plano", isPresented: isRenaming) {
            TextField("Nome", text: $planName)
            Button("Salvar") {
                if let renamingPlanID { viewModel.renamePlan(renamingPlanID, to: planName) }
            }
            Button("Cancelar", role: .cancel) {}
        }
        .confirmationDialog(
            "Apagar \(viewModel.currentPlan.name)?",
            isPresented: $isConfirmingRemoval,
            titleVisibility: .visible
        ) {
            Button("Apagar plano", role: .destructive, action: viewModel.removeCurrentPlan)
        } message: {
            Text("As tatuagens novas deste plano serão apagadas. As que você já tem continuam no corpo.")
        }
    }

    private var currentPlanID: Binding<UUID> {
        Binding(get: { viewModel.currentPlan.id }, set: viewModel.selectPlan)
    }

    private var isRenaming: Binding<Bool> {
        Binding(get: { renamingPlanID != nil }, set: { if !$0 { renamingPlanID = nil } })
    }

    private func startRenaming() {
        planName = viewModel.currentPlan.name
        renamingPlanID = viewModel.currentPlan.id
    }
}
