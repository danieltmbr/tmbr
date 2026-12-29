import Foundation
import Vapor
import WebCore
import Fluent
import WebAuth
import TmbrCore

struct EditCommentInput: Sendable {

    let id: CommentID

    let body: String

    init(id: CommentID, body: String) {
        self.id = id
        self.body = body
    }
}

extension Command where Self == PlainCommand<EditCommentInput, Comment> {

    static func editComment(
        database: Database,
        permission: AuthPermissionResolver<Comment>,
        validate: Validator<String> = .commentBody
    ) -> Self {
        PlainCommand { input in
            guard let comment = try await Comment.find(input.id, on: database) else {
                throw Abort(.notFound, reason: "Comment not found")
            }
            try await permission.grant(comment)
            let body = input.body.trimmingCharacters(in: .whitespacesAndNewlines)
            try validate(body)
            guard body != comment.body else { return comment }
            comment.body = body
            comment.editedAt = .now
            try await comment.save(on: database)
            try await comment.$author.load(on: database)
            return comment
        }
    }
}

extension CommandFactory<EditCommentInput, Comment> {

    static var editComment: Self {
        CommandFactory { request in
            .editComment(
                database: request.commandDB,
                permission: request.permissions.comments.edit
            )
            .logged(name: "Edit Comment", logger: request.logger)
        }
    }
}
