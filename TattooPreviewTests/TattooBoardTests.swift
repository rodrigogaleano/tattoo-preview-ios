import CoreGraphics
import Foundation
import Testing
@testable import TattooPreview

struct TattooBoardTests {
    private let artwork: TattooArtwork

    init() throws {
        artwork = TattooArtwork(image: try TattooImageDecoder.decode(try TestImages.png(width: 8, height: 8)))
    }

    private func tattoo(existing: Bool = false, planID: UUID? = nil) -> Tattoo {
        Tattoo(
            artwork: artwork,
            placement: TattooPlacement(uv: [0.5, 0.5], uvUnitsPerMeter: 1, width: 0.1, rotation: 0, opacity: 1),
            isExisting: existing,
            planID: planID
        )
    }

    @Test func startsWithPlanA() {
        let board = TattooBoard()

        #expect(board.plans.map(\.name) == ["Plano A"])
        #expect(board.currentPlanID == board.plans[0].id)
        #expect(board.tattoos.isEmpty)
    }

    @Test func newTattoosWithoutPlanGoToTheFirstPlan() {
        let existing = tattoo(existing: true)
        let new = tattoo()

        let board = TattooBoard(tattoos: [existing, new])

        #expect(board.tattoo(new.id)?.planID == board.plans[0].id)
        #expect(board.tattoo(existing.id)?.planID == nil)
    }

    @Test func unknownCurrentPlanFallsBackToTheFirst() {
        let plans = [TattooPlan(name: "Braço"), TattooPlan(name: "Costas")]

        let board = TattooBoard(plans: plans, currentPlanID: UUID())

        #expect(board.currentPlanID == plans[0].id)
    }

    @Test func showsExistingTattoosAndOnlyTheCurrentPlan() {
        var board = TattooBoard()
        let existing = tattoo(existing: true)
        let inA = tattoo()
        board.add(existing)
        board.add(inA)

        board.addPlan()
        let inB = tattoo()
        board.add(inB)

        #expect(board.visibleTattoos.map(\.id) == [existing.id, inB.id])
        board.selectPlan(board.plans[0].id)
        #expect(board.visibleTattoos.map(\.id) == [existing.id, inA.id])
    }

    @Test func addedPlansGetTheNextFreeLetter() {
        var board = TattooBoard()
        board.addPlan()
        board.renamePlan(board.plans[0].id, to: "Braço")

        let plan = board.addPlan()

        #expect(plan.name == "Plano A")
        #expect(board.plans.map(\.name) == ["Braço", "Plano B", "Plano A"])
        #expect(board.currentPlanID == plan.id)
    }

    @Test func defaultNameNumbersAfterZ() {
        let taken = "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map { "Plano \($0)" }

        #expect(TattooBoard.defaultName(avoiding: taken) == "Plano 27")
    }

    @Test func emptyNameIsIgnored() {
        var board = TattooBoard()

        board.renamePlan(board.currentPlanID, to: "   ")

        #expect(board.currentPlan.name == "Plano A")
    }

    @Test func markingExistingLeavesThePlanAndUnmarkingJoinsTheCurrent() {
        var board = TattooBoard()
        let new = tattoo()
        board.add(new)
        board.addPlan()

        board.setExisting(new.id, true)
        #expect(board.tattoo(new.id)?.planID == nil)
        #expect(board.visibleTattoos.map(\.id) == [new.id])

        board.setExisting(new.id, false)
        #expect(board.tattoo(new.id)?.planID == board.currentPlanID)
    }

    @Test func duplicatingCopiesOnlyNewTattoosOfTheCurrentPlan() throws {
        var board = TattooBoard()
        let existing = tattoo(existing: true)
        let original = tattoo()
        board.add(existing)
        board.add(original)
        let sourceID = board.currentPlanID

        let copies = board.duplicateCurrentPlan()

        let copy = try #require(copies.first)
        #expect(copies.count == 1)
        #expect(copy.id != original.id)
        #expect(copy.placement == original.placement)
        #expect(board.currentPlan.name == "Plano A (cópia)")
        #expect(board.visibleTattoos.map(\.id) == [existing.id, copy.id])
        #expect(board.tattoo(original.id)?.planID == sourceID)
    }

    @Test func editingACopyKeepsTheOriginal() throws {
        var board = TattooBoard()
        let original = tattoo()
        board.add(original)
        let copy = try #require(board.duplicateCurrentPlan().first)

        board.update(copy.id) { $0.placement.width = 0.3 }

        #expect(board.tattoo(original.id)?.placement.width == 0.1)
    }

    @Test func removingAPlanDropsItsNewTattoosAndKeepsExisting() {
        var board = TattooBoard()
        let existing = tattoo(existing: true)
        board.add(existing)
        let firstPlan = board.currentPlanID
        board.addPlan()
        let inB = tattoo()
        board.add(inB)

        let removed = board.removeCurrentPlan()

        #expect(removed == [inB.id])
        #expect(board.plans.map(\.id) == [firstPlan])
        #expect(board.currentPlanID == firstPlan)
        #expect(board.tattoos.map(\.id) == [existing.id])
    }

    @Test func lastPlanCannotBeRemoved() {
        var board = TattooBoard()
        board.add(tattoo())

        let removed = board.removeCurrentPlan()

        #expect(removed.isEmpty)
        #expect(board.plans.count == 1)
        #expect(board.tattoos.count == 1)
    }
}
