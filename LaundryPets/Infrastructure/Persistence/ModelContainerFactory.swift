import Foundation
import SwiftData

enum ModelContainerFactory {
    static func makeInMemory() throws -> ModelContainer {
        try make(configuration: ModelConfiguration(
            "LaundryPetsTests-\(UUID().uuidString)",
            schema: Schema(LaundryPetsSchemaV1.models),
            isStoredInMemoryOnly: true,
            cloudKitDatabase: .none
        ))
    }

    static func makePersistent(url: URL? = nil) throws -> ModelContainer {
        let schema = Schema(LaundryPetsSchemaV1.models)
        let configuration: ModelConfiguration
        if let url {
            configuration = ModelConfiguration(
                "LaundryPets",
                schema: schema,
                url: url,
                cloudKitDatabase: .none
            )
        } else {
            configuration = ModelConfiguration(
                "LaundryPets",
                schema: schema,
                isStoredInMemoryOnly: false,
                cloudKitDatabase: .none
            )
        }
        return try make(configuration: configuration)
    }

    private static func make(configuration: ModelConfiguration) throws -> ModelContainer {
        try ModelContainer(
            for: Schema(LaundryPetsSchemaV1.models),
            migrationPlan: LaundryPetsMigrationPlan.self,
            configurations: [configuration]
        )
    }
}
