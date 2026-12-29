import Foundation
import Vapor
import WebCore
import Fluent
import WebAuth
import TmbrCore

extension Command where Self == PlainCommand<Void, [Comment]> {

    /// The moderation queue across every target, oldest first.
    static func pendingComments(
        database: Database,
        permission: AuthPermissionResolver<Void>
    ) -> Self {
        PlainCommand { _ in
            try await permission.grant()
            return try await Comment.query(on: database)
                .filter(\.$status == .pending)
                .with(\.$author)
                .sort(\.$createdAt, .ascending)
                .limit(200)
                .all()
        }
    }
}

extension CommandFactory<Void, [Comment]> {

    static var pendingComments: Self {
        CommandFactory { request in
            .pendingComments(
                database: request.commandDB,
                permission: request.permissions.comments.review
            )
            .logged(name: "Pending Comments", logger: request.logger)
        }
    }
}
