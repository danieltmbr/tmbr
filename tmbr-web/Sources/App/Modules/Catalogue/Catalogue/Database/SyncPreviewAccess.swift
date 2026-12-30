import Fluent
import SQLKit

/// Brings `previews.parent_access` back in line with the items, because editing an item's access
/// didn't update its preview.
///
/// Unpromoted tracks follow their album or playlist. Notes can't be more visible than their item.
struct SyncPreviewAccess: AsyncMigration {

    private let containers = [(type: "album", table: "albums"), (type: "playlist", table: "playlists")]

    private let tables = ["albums", "books", "movies", "playlists", "podcasts", "songs"]

    func prepare(on database: Database) async throws {
        guard let sql = database as? SQLDatabase else {
            database.logger.warning("SyncPreviewAccess requires SQL database")
            return
        }

        for table in tables {
            try await sql.raw("""
                UPDATE previews
                SET parent_access = item.access
                FROM \(unsafeRaw: table) item
                WHERE item.preview_id = previews.id
                  AND previews.parent_access <> item.access
                """).run()
        }
        for container in containers {
            try await sql.raw("""
                UPDATE previews
                SET parent_access = item.access
                FROM container_entries entry, catalogue_categories category, \(unsafeRaw: container.table) item
                WHERE entry.preview_id = previews.id
                  AND entry.container_type = \(literal: container.type)
                  AND entry.container_id = item.id
                  AND category.id = previews.category_id
                  AND category.kind::text = 'promotable'
                  AND previews.parent_access <> item.access
                """).run()
        }
        try await sql.raw("""
            UPDATE notes
            SET access = 'private'
            FROM previews
            WHERE previews.id = notes.attachment_id
              AND previews.parent_access = 'private'
              AND notes.access = 'public'
            """).run()
    }

    func revert(on database: Database) async throws {
        // Data-only repair — no schema changes to roll back.
    }
}
