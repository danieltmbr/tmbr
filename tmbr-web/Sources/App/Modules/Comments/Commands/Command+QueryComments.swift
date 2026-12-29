import Foundation
import Vapor
import WebCore
import Fluent
import WebAuth
import TmbrCore

struct QueryCommentsInput: Sendable {

    /// Only comments on this target; `nil` for every target (e.g. the moderation queue).
    let target: CommentTarget?

    let status: CommentStatus?

    let page: PageInput

    init(target: CommentTarget? = nil, status: CommentStatus? = nil, page: PageInput = PageInput()) {
        self.target = target
        self.status = status
        self.page = page
    }
}

/// Comments matching the filters, newest first (same cursor semantics as every other paginated list).
/// What the viewer may see is up to the query permission (`Permission<QueryBuilder<Comment>>`).
struct QueryCommentsCommand: Command {

    typealias Input = QueryCommentsInput

    typealias Output = [Comment]

    private let database: Database

    private let access: CommandResolver<FetchParameters<CommentTarget>, UserID>

    private let permission: BasePermissionResolver<QueryBuilder<Comment>>

    init(
        database: Database,
        access: CommandResolver<FetchParameters<CommentTarget>, UserID>,
        permission: BasePermissionResolver<QueryBuilder<Comment>>
    ) {
        self.database = database
        self.access = access
        self.permission = permission
    }

    func execute(_ input: QueryCommentsInput) async throws -> [Comment] {
        let query = Comment.query(on: database)
        if let target = input.target {
            _ = try await access(target, for: .read)
            query.filter(target)
        }
        if let status = input.status {
            query.filter(\.$status == status)
        }
        try await permission.grant(query)
        return try await query
            .with(\.$author)
            .sort(\.$createdAt, .descending)
            .page(input.page)
            .all()
    }
}

extension CommandFactory<QueryCommentsInput, [Comment]> {

    static var queryComments: Self {
        CommandFactory { request in
            QueryCommentsCommand(
                database: request.commandDB,
                access: request.commands.comments.access,
                permission: request.permissions.comments.query
            )
            .logged(logger: request.logger)
        }
    }
}
