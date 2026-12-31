import Foundation
import Vapor
import WebCore
import Fluent
import WebAuth
import TmbrCore

struct DeleteAccountInput: Sendable {

    enum Comments: String, Codable, Sendable {

        case delete

        /// Published comments stay, without a name. The others were never public, so they go.
        case keep
    }

    let comments: Comments

    init(comments: Comments) {
        self.comments = comments
    }
}

/// Deletes the signed-in user's own account.
///
/// Most content tables delete their rows together with the owner, and posts and images would be left without one.
/// So an account that owns anything besides comments is refused, whatever its role.
struct DeleteAccountCommand: Command {

    typealias Input = DeleteAccountInput

    typealias Output = Void

    private let database: Database

    private let permission: AuthPermissionResolver<Void>

    init(database: Database, permission: AuthPermissionResolver<Void>) {
        self.database = database
        self.permission = permission
    }

    func execute(_ input: DeleteAccountInput) async throws {
        let user = try await permission.grant()
        try await database.transaction { database in
            guard try await !ownsContent(user.userID, on: database) else {
                throw Abort(.forbidden, reason: "This account owns content on the site, so it can't be deleted.")
            }
            let comments = Comment.query(on: database).filter(\.$author.$id == user.userID)
            if input.comments == .keep {
                comments.filter(\.$status != .published)
            }
            try await comments.delete()
            try await user.user.delete(on: database)
        }
    }

    private func ownsContent(_ userID: UserID, on database: Database) async throws -> Bool {
        let counts = [
            try await Post.query(on: database).filter(\.$author.$id == userID).count(),
            try await Note.query(on: database).filter(\.$author.$id == userID).count(),
            try await Image.query(on: database).filter(\.$owner.$id == userID).count(),
            try await Preview.query(on: database).filter(\.$parentOwner.$id == userID).count(),
            try await Song.query(on: database).filter(\.$owner.$id == userID).count(),
            try await Album.query(on: database).filter(\.$owner.$id == userID).count(),
            try await Playlist.query(on: database).filter(\.$owner.$id == userID).count(),
            try await Book.query(on: database).filter(\.$owner.$id == userID).count(),
            try await Movie.query(on: database).filter(\.$owner.$id == userID).count(),
            try await Podcast.query(on: database).filter(\.$owner.$id == userID).count()
        ]
        return counts.contains { $0 > 0 }
    }
}

extension CommandFactory<DeleteAccountInput, Void> {

    static var deleteAccount: Self {
        CommandFactory { request in
            DeleteAccountCommand(
                database: request.commandDB,
                permission: request.permissions.auth.deleteAccount
            )
            .logged(logger: request.logger)
        }
    }
}
