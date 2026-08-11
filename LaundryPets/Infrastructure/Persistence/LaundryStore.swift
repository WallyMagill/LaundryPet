import Foundation

nonisolated protocol LaundryStore: Sendable {
    func fetchPets() async throws -> [LaundryDomain.Pet]
    func fetchPet(id: UUID) async throws -> LaundryDomain.Pet?
    @discardableResult
    func createPet(
        _ pet: LaundryDomain.Pet,
        routine: LaundryDomain.LaundryRoutine
    ) async throws -> LaundryDomain.Pet
    @discardableResult
    func updatePet(_ pet: LaundryDomain.Pet) async throws -> LaundryDomain.Pet
    /// Persists user-editable pet values and its default routine in one save.
    /// Neither value is visible when validation or persistence fails.
    @discardableResult
    func updatePet(
        _ pet: LaundryDomain.Pet,
        routine: LaundryDomain.LaundryRoutine,
        at now: Date
    ) async throws -> LaundryDomain.Pet
    func deletePet(id: UUID) async throws
    /// Removes every persisted aggregate in one save.
    func deleteAllData() async throws

    func fetchRoutines(petID: UUID) async throws -> [LaundryDomain.LaundryRoutine]
    func fetchRoutine(id: UUID) async throws -> LaundryDomain.LaundryRoutine?
    @discardableResult
    func saveRoutine(
        _ routine: LaundryDomain.LaundryRoutine,
        petID: UUID,
        makeDefault: Bool,
        at now: Date
    ) async throws -> LaundryDomain.LaundryRoutine

    func fetchCycles(petID: UUID) async throws -> [LaundryDomain.LaundryCycle]
    func fetchCycle(id: UUID) async throws -> LaundryDomain.LaundryCycle?
    func fetchActiveCycles() async throws -> [LaundryDomain.LaundryCycle]
    func fetchActiveCycle(petID: UUID) async throws -> LaundryDomain.LaundryCycle?
    func startCycle(
        petID: UUID,
        routineID: UUID,
        at now: Date
    ) async throws -> LaundryDomain.CycleTransition
    func apply(
        _ command: LaundryDomain.CycleCommand,
        to cycleID: UUID,
        expectedRevision: Int?,
        at now: Date
    ) async throws -> LaundryDomain.CycleTransition
    /// Returns only cycles whose persisted state changed during reconciliation.
    func reconcileActiveCycles(at now: Date) async throws -> [LaundryDomain.CycleTransition]

    func fetchEvents(cycleID: UUID) async throws -> [LaundryDomain.CycleEvent]
    func historySummary(petID: UUID) async throws -> LaundryDomain.HistorySummary
}

extension LaundryStore {
    func apply(
        _ command: LaundryDomain.CycleCommand,
        to cycleID: UUID,
        at now: Date
    ) async throws -> LaundryDomain.CycleTransition {
        try await apply(
            command,
            to: cycleID,
            expectedRevision: nil,
            at: now
        )
    }
}
