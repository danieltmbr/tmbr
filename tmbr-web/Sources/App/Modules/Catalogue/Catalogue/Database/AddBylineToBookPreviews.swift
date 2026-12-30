import Fluent
import SQLKit

/// Book previews read "by Rick Rubin", like those of songs and albums. Rewrites the ones saved before.
struct AddBylineToBookPreviews: AsyncMigration {

    func prepare(on database: Database) async throws {
        guard let sql = database as? SQLDatabase else {
            database.logger.warning("AddBylineToBookPreviews requires SQL database")
            return
        }
        try await sql.raw("""
            UPDATE previews
            SET secondary_info = 'by ' || books.author
            FROM books
            WHERE books.preview_id = previews.id
            """).run()
    }

    func revert(on database: Database) async throws {
        guard let sql = database as? SQLDatabase else { return }
        try await sql.raw("""
            UPDATE previews
            SET secondary_info = books.author
            FROM books
            WHERE books.preview_id = previews.id
            """).run()
    }
}
