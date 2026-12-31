import Fluent
import Foundation
import SQLKit

/// The display name becomes the only public name, and changing it is recorded.
///
/// Comments used to fall back to the full name. It is copied into empty display names, so existing
/// comments keep their name. Commas go: they separate a name from the author mark.
public struct AddUserDisplayNameChangedAt: AsyncMigration {

    public var name: String { "AuthKit.AddUserDisplayNameChangedAt" }

    public init() {}

    public func prepare(on database: Database) async throws {
        try await database.schema(User.schema)
            .field("display_name_changed_at", .datetime)
            .update()

        guard let sql = database as? SQLDatabase else { return }
        try await sql.raw("""
            UPDATE users
            SET display_name = NULLIF(TRIM(LEFT(TRIM(CONCAT_WS(' ',
                NULLIF(TRIM(REPLACE(first_name, ',', '')), ''),
                NULLIF(TRIM(REPLACE(last_name, ',', '')), '')
            )), 50)), '')
            WHERE NULLIF(TRIM(display_name), '') IS NULL
            """).run()
        try await sql.raw("""
            UPDATE users
            SET display_name = NULLIF(TRIM(REPLACE(display_name, ',', '')), '')
            WHERE display_name LIKE '%,%'
            """).run()
    }

    public func revert(on database: Database) async throws {
        try await database.schema(User.schema)
            .deleteField("display_name_changed_at")
            .update()
    }
}
