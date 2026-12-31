import Foundation
import Vapor
import WebCore
import Fluent
import WebAuth
import TmbrCore

/// Whether the signed-in user's next comment on `target` will wait for approval.
///
/// Approval is a one-time step: a user is trusted everywhere once any of their comments
/// has been published. A new display name starts this over: only comments written after
/// the change count. The target's owner and admins never need approval.
struct CommentApprovalCommand: Command {

    typealias Input = CommentTarget

    typealias Output = Bool

    private let database: Database

    private let access: CommandResolver<FetchParameters<CommentTarget>, UserID>

    private let bypass: AuthPermissionResolver<UserID>

    private let commenter: AuthPermissionResolver<Void>

    init(
        database: Database,
        access: CommandResolver<FetchParameters<CommentTarget>, UserID>,
        bypass: AuthPermissionResolver<UserID>,
        commenter: AuthPermissionResolver<Void>
    ) {
        self.database = database
        self.access = access
        self.bypass = bypass
        self.commenter = commenter
    }

    func execute(_ target: CommentTarget) async throws -> Bool {
        let user = try await commenter.grant()
        let ownerID = try await access(target, for: .write)
        if (try? await bypass.grant(ownerID)) != nil {
            return false
        }
        let published = Comment.query(on: database)
            .filter(\.$author.$id == user.userID)
            .filter(\.$status == .published)
        if let nameChangedAt = user.displayNameChangedAt {
            published.filter(\.$createdAt > nameChangedAt)
        }
        return try await published.first() == nil
    }
}

extension CommandFactory<CommentTarget, Bool> {

    static var commentApproval: Self {
        CommandFactory { request in
            CommentApprovalCommand(
                database: request.commandDB,
                access: request.commands.comments.access,
                bypass: request.permissions.comments.bypassApproval,
                commenter: request.permissions.comments.commenter
            )
            .logged(logger: request.logger)
        }
    }
}
