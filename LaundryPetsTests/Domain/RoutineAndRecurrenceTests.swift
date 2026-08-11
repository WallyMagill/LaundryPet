import Foundation
import Testing
@testable import LaundryPets

@Suite("Laundry routines and recurrence")
struct RoutineAndRecurrenceTests {
    @Test("All supported presets produce valid, intentional steps")
    func presets() throws {
        let washDryPutAway = try LaundryDomain.LaundryRoutine.preset(.washDryPutAway)
        #expect(washDryPutAway.steps.map(\.kind) == [.wash, .dry, .putAway])
        #expect(washDryPutAway.steps.map(\.isTimed) == [true, true, false])

        let hangDry = try LaundryDomain.LaundryRoutine.preset(.washHangDryPutAway)
        #expect(hangDry.steps.map(\.kind) == [.wash, .hangDry, .putAway])
        #expect(hangDry.steps.map(\.isTimed) == [true, false, false])

        let washDry = try LaundryDomain.LaundryRoutine.preset(.washDry)
        #expect(washDry.steps.map(\.kind) == [.wash, .dry])
    }

    @Test("Custom timed and manual steps round-trip through Codable")
    func customRoutineRoundTrip() throws {
        let pretreat = try LaundryDomain.RoutineStep(
            kind: .custom("Pretreat"),
            behavior: .timed(duration: 15 * 60)
        )
        let sort = try LaundryDomain.RoutineStep(
            kind: .custom("Sort & store"),
            behavior: .manual
        )
        let routine = try LaundryDomain.LaundryRoutine(
            name: "Delicates",
            steps: [pretreat, sort],
            recurrence: .everyDays(10)
        )

        let data = try JSONEncoder().encode(routine)
        let decoded = try JSONDecoder().decode(LaundryDomain.LaundryRoutine.self, from: data)
        #expect(decoded == routine)
        let decodedDuration = try #require(decoded.steps[0].duration)
        #expect(abs(decodedDuration - (15 * 60)) < 0.001)
        #expect(decoded.steps[1].duration == nil)
    }

    @Test("Invalid routine input is rejected as domain data")
    func invalidInput() throws {
        #expect(throws: LaundryDomain.Error.invalidDuration(0)) {
            try LaundryDomain.RoutineStep(kind: .wash, behavior: .timed(duration: 0))
        }
        #expect(throws: LaundryDomain.Error.invalidCustomStepName) {
            try LaundryDomain.RoutineStep(kind: .custom("  "), behavior: .manual)
        }

        let step = try LaundryDomain.RoutineStep(kind: .putAway, behavior: .manual)
        #expect(throws: LaundryDomain.Error.invalidRecurrence) {
            try LaundryDomain.LaundryRoutine(
                name: "Invalid",
                steps: [step],
                recurrence: .everyDays(0)
            )
        }
    }

    @Test("Recurrence uses an injected calendar deterministically")
    func recurrence() throws {
        let anchor = Date(timeIntervalSince1970: 1_704_067_200) // 2024-01-01 UTC
        let calculator = LaundryDomain.RecurrenceCalculator(calendar: .gregorianUTC)
        let due = try #require(try calculator.nextDueDate(after: anchor, rule: .everyDays(7)))
        #expect(due.timeIntervalSince(anchor) == 7 * 24 * 60 * 60)

        let monday = try #require(try calculator.nextDueDate(
            after: anchor.addingTimeInterval(60),
            rule: .weekly(weekday: .monday, interval: 2)
        ))
        #expect(monday > anchor)

        #expect(try calculator.nextDueDate(after: anchor, rule: .asNeeded) == nil)
    }

    @Test("A companion explicitly represents a category or person")
    func responsibility() throws {
        let routine = try LaundryDomain.LaundryRoutine.preset(.washDry)
        let categoryPet = try LaundryDomain.Pet(
            name: "Tumble",
            createdAt: Date(timeIntervalSince1970: 0),
            responsibility: .category(.towels),
            defaultRoutineID: routine.id
        )
        #expect(categoryPet.responsibility.displayName == "Towels")
        #expect(categoryPet.characterID == "tumble")

        let personPet = try LaundryDomain.Pet(
            name: "Pip",
            createdAt: Date(timeIntervalSince1970: 0),
            responsibility: .person("Sam"),
            defaultRoutineID: routine.id
        )
        #expect(personPet.responsibility.displayName == "Sam")
    }

    @Test("Care state rejects a cycle belonging to another pet")
    func careStateIdentity() throws {
        let routine = try LaundryDomain.LaundryRoutine.preset(.washDry)
        let firstPet = try LaundryDomain.Pet(
            name: "Tumble",
            createdAt: Date(timeIntervalSince1970: 0),
            defaultRoutineID: routine.id
        )
        let otherCycle = try LaundryDomain.CycleStateMachine().start(
            petID: UUID(),
            routine: routine,
            now: Date(timeIntervalSince1970: 0)
        ).after

        do {
            _ = try LaundryDomain.CareStatePolicy(calendar: .gregorianUTC).state(
                for: firstPet,
                routine: routine,
                activeCycle: otherCycle,
                now: Date(timeIntervalSince1970: 0)
            )
            Issue.record("An unrelated cycle should not affect this pet's care state")
        } catch let error as LaundryDomain.Error {
            guard case .invariantViolation = error else {
                Issue.record("Unexpected error: \(error)")
                return
            }
        }
    }
}
