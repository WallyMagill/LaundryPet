import SwiftData

nonisolated enum LaundryPetsSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            PetRecord.self,
            RoutineRecord.self,
            CycleRecord.self,
            ActiveCycleLeaseRecord.self,
            CycleEventRecord.self
        ]
    }
}

nonisolated enum LaundryPetsMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [LaundryPetsSchemaV1.self]
    }

    /// V1 is the clean-slate baseline. Future versions must add explicit
    /// migration stages here rather than relying on accidental inference.
    static var stages: [MigrationStage] { [] }
}

/// Architecture-document spelling retained as a convenience for callers.
typealias LaundrySchemaV1 = LaundryPetsSchemaV1
