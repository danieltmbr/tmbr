import Fluent
import Foundation
import SQLKit

/// Lets a comment outlive its author, who can choose that when deleting their account.
struct KeepCommentsOfDeletedUsers: AsyncMigration {

    func prepare(on database: Database) async throws {
        guard let sql = database as? SQLDatabase else { return }
        try await sql.raw("""
            ALTER TABLE comments
            ALTER COLUMN author_id DROP NOT NULL,
            DROP CONSTRAINT comments_author_id_fkey,
            ADD CONSTRAINT comments_author_id_fkey
                FOREIGN KEY (author_id) REFERENCES users (id) ON DELETE SET NULL
            """).run()
    }

    func revert(on database: Database) async throws {
        guard let sql = database as? SQLDatabase else { return }
        try await sql.raw("DELETE FROM comments WHERE author_id IS NULL").run()
        try await sql.raw("""
            ALTER TABLE comments
            ALTER COLUMN author_id SET NOT NULL,
            DROP CONSTRAINT comments_author_id_fkey,
            ADD CONSTRAINT comments_author_id_fkey
                FOREIGN KEY (author_id) REFERENCES users (id) ON DELETE CASCADE
            """).run()
    }
}
