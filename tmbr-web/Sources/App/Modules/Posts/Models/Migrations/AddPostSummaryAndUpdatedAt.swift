import Fluent
import SQLKit

struct AddPostSummaryAndUpdatedAt: AsyncMigration {
    func prepare(on database: Database) async throws {
        guard let sqlDB = database as? SQLDatabase else { return }
        try await sqlDB.raw("ALTER TABLE posts ADD COLUMN IF NOT EXISTS summary TEXT").run()
        try await sqlDB.raw("ALTER TABLE posts ADD COLUMN IF NOT EXISTS updated_at TIMESTAMPTZ").run()
        try await sqlDB.raw("""
            UPDATE posts
            SET updated_at = COALESCE(published_at, created_at::timestamptz)
            WHERE updated_at IS NULL
            """).run()
    }

    func revert(on database: Database) async throws {
        guard let sqlDB = database as? SQLDatabase else { return }
        try await sqlDB.raw("ALTER TABLE posts DROP COLUMN IF EXISTS summary").run()
        try await sqlDB.raw("ALTER TABLE posts DROP COLUMN IF EXISTS updated_at").run()
    }
}
