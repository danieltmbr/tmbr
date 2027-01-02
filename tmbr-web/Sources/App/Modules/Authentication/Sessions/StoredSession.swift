import Crypto
import Fluent
import Foundation
import Vapor

/// A session kept in the database, so people stay signed in when the server restarts.
final class StoredSession: Model, @unchecked Sendable {

    static let schema = "sessions"

    /// Hash of the ID in the cookie: reading this table isn't enough to take over a session.
    @ID(custom: "id", generatedBy: .user)
    var id: String?

    @Field(key: "data")
    var data: SessionData

    @Field(key: "expires_at")
    var expiresAt: Date

    init() {}

    init(sessionID: SessionID, data: SessionData, expiresAt: Date) {
        self.id = Self.id(for: sessionID)
        self.data = data
        self.expiresAt = expiresAt
    }

    static func id(for sessionID: SessionID) -> String {
        SHA256.hash(data: Data(sessionID.string.utf8)).hex
    }
}
