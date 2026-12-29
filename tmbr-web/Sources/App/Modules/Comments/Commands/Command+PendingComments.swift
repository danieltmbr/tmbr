import Foundation
import Vapor
import WebCore
import Fluent
import WebAuth
import TmbrCore

extension Command where Self == PlainCommand<Void, [Comment]> {

    /// The moderation queue across every target, oldest first.
    static func pendingComments(
        permission: AuthPermissionResolver<Void>,
        query: CommandResolver<QueryCommentsInput, [Comment]>
    ) -> Self {
        PlainCommand { _ in
            try await permission.grant()
            let limit = 200
            // A page holds one extra comment to signal a next page; the queue doesn't paginate.
            let newestFirst = try await query(QueryCommentsInput(status: .pending, page: PageInput(limit: limit)))
            return newestFirst.prefix(limit).reversed()
        }
    }
}

extension CommandFactory<Void, [Comment]> {

    static var pendingComments: Self {
        CommandFactory { request in
            .pendingComments(
                permission: request.permissions.comments.review,
                query: request.commands.comments.query
            )
            .logged(name: "Pending Comments", logger: request.logger)
        }
    }
}
