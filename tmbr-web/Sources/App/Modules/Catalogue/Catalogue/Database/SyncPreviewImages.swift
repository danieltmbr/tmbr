import Fluent
import SQLKit

/// Fills in `previews.image_id` from the items' covers, because saving an item left it empty.
struct SyncPreviewImages: AsyncMigration {

    private let covers = [
        (table: "albums", column: "artwork_id"),
        (table: "books", column: "cover_id"),
        (table: "movies", column: "cover_id"),
        (table: "playlists", column: "artwork_id"),
        (table: "podcasts", column: "artwork_id"),
        (table: "songs", column: "artwork_id"),
    ]

    func prepare(on database: Database) async throws {
        guard let sql = database as? SQLDatabase else {
            database.logger.warning("SyncPreviewImages requires SQL database")
            return
        }

        for cover in covers {
            try await sql.raw("""
                UPDATE previews
                SET image_id = item.\(unsafeRaw: cover.column)
                FROM \(unsafeRaw: cover.table) item
                WHERE item.preview_id = previews.id
                  AND previews.image_id IS DISTINCT FROM item.\(unsafeRaw: cover.column)
                """).run()
        }
    }

    func revert(on database: Database) async throws {
        // Data-only repair — no schema changes to roll back.
    }
}
