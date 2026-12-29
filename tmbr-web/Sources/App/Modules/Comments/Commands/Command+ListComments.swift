import Foundation
import Vapor
import WebCore
import Fluent
import WebAuth
import TmbrCore

struct ListCommentsInput: Sendable {

    let target: CommentTarget

    let page: PageInput

    init(target: CommentTarget, page: PageInput = PageInput()) {
        self.target = target
        self.page = page
    }
}

/// Comments on a target, newest first (same cursor semantics as every other paginated list).
/// Everyone sees published comments; a signed-in user also sees their own pending ones.
struct ListCommentsCommand: Command {

    typealias Input = ListCommentsInput

    typealias Output = [Comment]

    private let database: Database

    private let access: CommandResolver<FetchParameters<CommentTarget>, UserID>

    private let permission: BasePermissionResolver<Void>

    init(
        database: Database,
        access: CommandResolver<FetchParameters<CommentTarget>, UserID>,
        permission: BasePermissionResolver<Void>
    ) {
        self.database = database
        self.access = access
        self.permission = permission
    }

    func execute(_ input: ListCommentsInput) async throws -> [Comment] {
        let viewer = try await permission.grant()
        _ = try await access(input.target, for: .read)
        return try await Comment.query(on: database)
            .filter(input.target)
            .group(.or) { group in
                group.filter(\.$status == .published)
                if let viewerID = viewer?.userID {
                    group.group(.and) { own in
                        own.filter(\.$status == .pending)
                        own.filter(\.$author.$id == viewerID)
                    }
                }
            }
            .with(\.$author)
            .sort(\.$createdAt, .descending)
            .page(input.page)
            .all()
    }
}

extension CommandFactory<ListCommentsInput, [Comment]> {

    static var listComments: Self {
        CommandFactory { request in
            ListCommentsCommand(
                database: request.commandDB,
                access: request.commands.comments.access,
                permission: request.permissions.comments.view
            )
            .logged(logger: request.logger)
        }
    }
}
