import Fluent
import SQLKit

/// Adds the Postgres extension that `QueryBuilder.filter(_:contains:)` ignores accents with.
public struct EnableUnaccent: AsyncMigration {

    public init() {}

    public func prepare(on database: Database) async throws {
        guard let sql = database as? SQLDatabase else {
            database.logger.warning("EnableUnaccent requires SQL database")
            return
        }
        try await sql.raw("CREATE EXTENSION IF NOT EXISTS unaccent").run()
    }

    public func revert(on database: Database) async throws {
        guard let sql = database as? SQLDatabase else { return }
        try await sql.raw("DROP EXTENSION IF EXISTS unaccent").run()
    }
}
