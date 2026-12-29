import Foundation
import Vapor
import WebCore
import Fluent
import WebAuth
import TmbrCore

struct CreateCommentInput: Sendable {

    let target: CommentTarget

    let body: String

    init(target: CommentTarget, body: String) {
        self.target = target
        self.body = body
    }
}

struct CreateCommentCommand: Command {

    typealias Input = CreateCommentInput

    typealias Output = Comment

    private let database: Database

    private let logger: Logger

    private let needsApproval: CommandResolver<CommentTarget, Bool>

    private let permission: AuthPermissionResolver<Void>

    private let rateLimit: Int

    private let rateWindow: TimeInterval

    private let validate: Validator<String>

    init(
        database: Database,
        logger: Logger,
        needsApproval: CommandResolver<CommentTarget, Bool>,
        permission: AuthPermissionResolver<Void>,
        rateLimit: Int = 5,
        rateWindow: TimeInterval = 5 * 60,
        validate: Validator<String> = .commentBody
    ) {
        self.database = database
        self.logger = logger
        self.needsApproval = needsApproval
        self.permission = permission
        self.rateLimit = rateLimit
        self.rateWindow = rateWindow
        self.validate = validate
    }

    func execute(_ input: CreateCommentInput) async throws -> Comment {
        let user = try await permission.grant()
        let body = input.body.trimmingCharacters(in: .whitespacesAndNewlines)
        try validate(body)

        let recent = try await Comment.query(on: database)
            .filter(\.$author.$id == user.userID)
            .filter(\.$createdAt > Date.now.addingTimeInterval(-rateWindow))
            .count()
        guard recent < rateLimit else {
            logger.warning("Comment rate limit hit", metadata: [
                "userID": "\(user.userID)",
                "target": "\(input.target)",
                "recentComments": "\(recent)",
                "windowSeconds": "\(Int(rateWindow))"
            ])
            throw Abort(.tooManyRequests, reason: "You're commenting too quickly. Please wait a few minutes and try again.")
        }

        // Also checks that the target exists and accepts comments.
        let pending = try await needsApproval(input.target)
        let comment = Comment(
            target: input.target,
            authorID: user.userID,
            body: body,
            status: pending ? .pending : .published
        )
        try await comment.save(on: database)
        try await comment.$author.load(on: database)
        return comment
    }
}

extension Validator<String> {

    static let commentBodyMaximumLength = 2_000

    /// Expects an already trimmed body.
    static var commentBody: Self {
        Validator { body in
            guard !body.isEmpty else {
                throw Abort(.badRequest, reason: "A comment can't be empty.")
            }
            guard body.count <= commentBodyMaximumLength else {
                throw Abort(.badRequest, reason: "A comment can be at most \(commentBodyMaximumLength) characters long.")
            }
        }
    }
}

extension CommandFactory<CreateCommentInput, Comment> {

    static var createComment: Self {
        CommandFactory { request in
            CreateCommentCommand(
                database: request.commandDB,
                logger: request.logger,
                needsApproval: request.commands.comments.approval,
                permission: request.permissions.comments.create
            )
            .logged(logger: request.logger)
        }
    }
}
