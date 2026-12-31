import Fluent
import SQLKit

/// Adds the type of posts. The ones written before are labelled by their language: Hungarian ones
/// are poems and English ones are essays, except those listed here.
struct AddPostType: AsyncMigration {

    func prepare(on database: Database) async throws {
        guard let sql = database as? SQLDatabase else {
            database.logger.warning("AddPostType requires SQL database")
            return
        }
        try await sql.raw("ALTER TABLE posts ADD COLUMN IF NOT EXISTS type TEXT").run()
        try await sql.raw("""
            UPDATE posts
            SET type = CASE
                WHEN trim(title) IN ('Half marathon', 'Heaven and Hell') THEN 'poem'
                WHEN trim(title) IN ('Marcsi & Ati', 'Űr', 'Elégett gyufaszál') THEN 'essay'
                WHEN language = 'hu' THEN 'poem'
                ELSE 'essay'
            END
            """).run()
        try await sql.raw("ALTER TABLE posts ALTER COLUMN type SET NOT NULL").run()
    }

    func revert(on database: Database) async throws {
        try await database.schema(Post.schema)
            .deleteField("type")
            .update()
    }
}
