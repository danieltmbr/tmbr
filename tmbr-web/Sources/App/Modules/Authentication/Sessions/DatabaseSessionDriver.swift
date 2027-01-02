import Fluent
import Foundation
import Vapor

/// Keeps sessions in the database until nobody used them for `lifetime`.
///
/// Fluent has a driver too, but that one saves the session on every request, which can undo what another
/// request has just changed, and it never deletes old sessions.
struct DatabaseSessionDriver: AsyncSessionDriver {

    /// The session as it was when the request started.
    private struct StoredSessionKey: StorageKey {
        typealias Value = StoredSession
    }

    static let lifetime: TimeInterval = 30 * 24 * 60 * 60

    /// Using a session extends it, but not more than once in this time.
    private let extensionInterval: TimeInterval = 24 * 60 * 60

    func createSession(_ data: SessionData, for request: Request) async throws -> SessionID {
        let sessionID = SessionID(string: [UInt8].random(count: 32).base64String())
        // Visitors with the cookie of an old session get a new, empty one. There is nothing to keep in it.
        guard !data.snapshot.isEmpty else { return sessionID }
        try await StoredSession.query(on: request.db).filter(\.$expiresAt <= .now).delete()
        try await StoredSession(sessionID: sessionID, data: data, expiresAt: .now + Self.lifetime).create(on: request.db)
        return sessionID
    }

    func readSession(_ sessionID: SessionID, for request: Request) async throws -> SessionData? {
        let session = try await StoredSession.query(on: request.db)
            .filter(\.$id == StoredSession.id(for: sessionID))
            .filter(\.$expiresAt > .now)
            .first()
        request.storage[StoredSessionKey.self] = session
        return session?.data
    }

    func updateSession(_ sessionID: SessionID, to data: SessionData, for request: Request) async throws -> SessionID {
        guard let session = request.storage[StoredSessionKey.self] else { return sessionID }
        guard !data.snapshot.isEmpty else {
            try await deleteSession(sessionID, for: request)
            return sessionID
        }
        let expiresAt = Date.now + Self.lifetime
        let needsExtension = expiresAt.timeIntervalSince(session.expiresAt) > extensionInterval
        guard data != session.data || needsExtension else { return sessionID }
        session.data = data
        session.expiresAt = expiresAt
        try await session.update(on: request.db)
        return sessionID
    }

    func deleteSession(_ sessionID: SessionID, for request: Request) async throws {
        try await StoredSession.query(on: request.db)
            .filter(\.$id == StoredSession.id(for: sessionID))
            .delete()
    }
}
