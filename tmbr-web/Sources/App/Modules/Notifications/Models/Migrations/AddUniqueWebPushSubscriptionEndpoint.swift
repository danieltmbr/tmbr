import Fluent
import SQLKit

/// Keeps one subscription per endpoint. Browsers that subscribed more than once got every notification repeatedly.
struct AddUniqueWebPushSubscriptionEndpoint: AsyncMigration {

    func prepare(on database: Database) async throws {
        guard let sqlDB = database as? SQLDatabase else { return }
        try await sqlDB.raw("""
            DELETE FROM web_push_subscriptions duplicate
            USING web_push_subscriptions kept
            WHERE duplicate.endpoint = kept.endpoint AND duplicate.id < kept.id
            """).run()
        // On a hash: an index can't hold very long values, and old rows were never limited in length.
        try await sqlDB.raw("""
            CREATE UNIQUE INDEX web_push_subscriptions_endpoint_unique
            ON web_push_subscriptions (md5(endpoint))
            """).run()
    }

    func revert(on database: Database) async throws {
        guard let sqlDB = database as? SQLDatabase else { return }
        try await sqlDB.raw("DROP INDEX IF EXISTS web_push_subscriptions_endpoint_unique").run()
    }
}
