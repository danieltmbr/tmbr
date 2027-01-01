import Fluent

struct AddPageKeyToImage: AsyncMigration {
    func prepare(on database: Database) async throws {
        try await database.schema("gallery")
            .field("page_key", .string)
            .update()
    }

    func revert(on database: Database) async throws {
        try await database.schema("gallery")
            .deleteField("page_key")
            .update()
    }
}
