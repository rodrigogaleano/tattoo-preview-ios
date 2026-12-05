import Foundation

/// Todas as tatuagens e os planos que as agrupam. No corpo aparecem as que o usuário já tem
/// mais as novas do plano atual. Sempre existe ao menos um plano.
nonisolated struct TattooBoard: Equatable {
    /// Em ordem de desenho: as últimas ficam por cima.
    private(set) var tattoos: [Tattoo]
    private(set) var plans: [TattooPlan]
    private(set) var currentPlanID: UUID

    /// Tatuagem nova sem plano válido (save antigo ou plano perdido) vai para o primeiro plano.
    init(tattoos: [Tattoo] = [], plans: [TattooPlan] = [], currentPlanID: UUID? = nil) {
        let plans = plans.isEmpty ? [TattooPlan(name: Self.defaultName(avoiding: []))] : plans
        let planIDs = Set(plans.map(\.id))
        self.plans = plans
        self.currentPlanID = currentPlanID.flatMap { planIDs.contains($0) ? $0 : nil } ?? plans[0].id
        self.tattoos = tattoos.map { tattoo in
            var tattoo = tattoo
            if tattoo.isExisting {
                tattoo.planID = nil
            } else if !planIDs.contains(tattoo.planID ?? UUID()) {
                tattoo.planID = plans[0].id
            }
            return tattoo
        }
    }

    var currentPlan: TattooPlan {
        plans.first { $0.id == currentPlanID } ?? plans[0]
    }

    var visibleTattoos: [Tattoo] {
        tattoos.filter { $0.isExisting || $0.planID == currentPlanID }
    }

    func tattoo(_ id: UUID) -> Tattoo? {
        tattoos.first { $0.id == id }
    }

    /// Tatuagem nova entra no plano atual.
    mutating func add(_ tattoo: Tattoo) {
        var tattoo = tattoo
        tattoo.planID = tattoo.isExisting ? nil : currentPlanID
        tattoos.append(tattoo)
    }

    mutating func update(_ id: UUID, _ change: (inout Tattoo) -> Void) {
        guard let index = tattoos.firstIndex(where: { $0.id == id }) else { return }
        change(&tattoos[index])
    }

    /// Ao desmarcar, a tatuagem volta a ser nova no plano atual.
    mutating func setExisting(_ id: UUID, _ isExisting: Bool) {
        let planID = currentPlanID
        update(id) {
            $0.isExisting = isExisting
            $0.planID = isExisting ? nil : planID
        }
    }

    mutating func remove(_ id: UUID) {
        tattoos.removeAll { $0.id == id }
    }

    mutating func selectPlan(_ id: UUID) {
        guard plans.contains(where: { $0.id == id }) else { return }
        currentPlanID = id
    }

    /// O plano novo começa vazio e vira o atual.
    @discardableResult
    mutating func addPlan() -> TattooPlan {
        let plan = TattooPlan(name: Self.defaultName(avoiding: plans.map(\.name)))
        plans.append(plan)
        currentPlanID = plan.id
        return plan
    }

    /// Nome vazio é ignorado.
    mutating func renamePlan(_ id: UUID, to name: String) {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, let index = plans.firstIndex(where: { $0.id == id }) else { return }
        plans[index].name = name
    }

    /// Copia as tatuagens novas do plano atual com ids novos, para variar sem mexer no original.
    /// O plano copiado vira o atual. Retorna as cópias, que precisam ter a arte salva.
    @discardableResult
    mutating func duplicateCurrentPlan() -> [Tattoo] {
        let source = currentPlan
        let plan = TattooPlan(name: "\(source.name) (cópia)")
        let copies = tattoos.filter { $0.planID == source.id }.map {
            Tattoo(artwork: $0.artwork, placement: $0.placement, planID: plan.id)
        }
        plans.append(plan)
        tattoos += copies
        currentPlanID = plan.id
        return copies
    }

    /// Apaga o plano atual e as tatuagens novas dele; o último plano não pode ser apagado.
    /// Retorna os ids das tatuagens apagadas, para apagar as artes.
    @discardableResult
    mutating func removeCurrentPlan() -> [UUID] {
        guard plans.count > 1, let index = plans.firstIndex(where: { $0.id == currentPlanID }) else { return [] }
        let removed = tattoos.filter { $0.planID == currentPlanID }.map(\.id)
        tattoos.removeAll { $0.planID == currentPlanID }
        plans.remove(at: index)
        currentPlanID = plans[max(0, index - 1)].id
        return removed
    }

    /// "Plano A", "Plano B"…; depois do Z, numera.
    static func defaultName(avoiding names: [String]) -> String {
        let taken = Set(names)
        let letters = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map { "Plano \($0)" }
        if let name = letters.first(where: { !taken.contains($0) }) { return name }
        var number = letters.count + 1
        while taken.contains("Plano \(number)") { number += 1 }
        return "Plano \(number)"
    }
}
