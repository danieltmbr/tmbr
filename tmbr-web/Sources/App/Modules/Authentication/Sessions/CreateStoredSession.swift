import Fluent

struct CreateStoredSession: AsyncMigration {

    func prepare(on database: Database) async throws {
        try await database.schema(StoredSession.schema)
            .field("id", .string, .identifier(auto: false))
            .field("data", .json, .required)
            .field("expires_at", .datetime, .required)
            .create()
    }

    func revert(on database: Database) async throws {
        try await database.schema(StoredSession.schema).delete()
    }
}
