import Fluent
import Foundation
import SQLKit

struct CreateComment: AsyncMigration {

    func prepare(on database: Database) async throws {
        try await database.schema(Comment.schema)
            .id()
            .field("post_id", .int, .references("posts", "id", onDelete: .cascade))
            .field("preview_id", .uuid, .references("previews", "id", onDelete: .cascade))
            .field("author_id", .int, .required, .references("users", "id", onDelete: .cascade))
            .field("body", .string, .required)
            .field("status", .string, .required)
            .field("created_at", .datetime, .required)
            .field("edited_at", .datetime)
            .field("updated_at", .datetime)
            .create()

        guard let sql = database as? SQLDatabase else { return }

        // Exactly one target per comment. Fluent has no API for CHECK constraints.
        try await sql.raw("""
            ALTER TABLE comments
            ADD CONSTRAINT comments_single_target
            CHECK (num_nonnulls(post_id, preview_id) = 1)
            """).run()

        try await sql.raw("""
            CREATE INDEX comments_post_index
            ON comments (post_id, status, created_at)
            WHERE post_id IS NOT NULL
            """).run()

        try await sql.raw("""
            CREATE INDEX comments_preview_index
            ON comments (preview_id, status, created_at)
            WHERE preview_id IS NOT NULL
            """).run()

        // Trust and rate-limit lookups are per author.
        try await sql.raw("""
            CREATE INDEX comments_author_index
            ON comments (author_id, status, created_at)
            """).run()
    }

    func revert(on database: Database) async throws {
        // Indexes and the CHECK constraint are dropped together with the table.
        try await database.schema(Comment.schema).delete()
    }
}
