import Fluent
import Foundation

public struct AddUserDisplayName: AsyncMigration {

    public var name: String { "AuthKit.AddUserDisplayName" }

    public init() {}

    public func prepare(on database: Database) async throws {
        try await database.schema(User.schema)
            .field("display_name", .string)
            .update()
    }

    public func revert(on database: Database) async throws {
        try await database.schema(User.schema)
            .deleteField("display_name")
            .update()
    }
}
