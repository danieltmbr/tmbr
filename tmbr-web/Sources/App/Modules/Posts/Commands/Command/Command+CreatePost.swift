import Foundation
import Vapor
import WebCore
import Logging
import Fluent
import WebAuth

struct CreatePostCommand: Command {
    
    typealias Input = PostInput
    
    typealias Output = Post

    private let database: Database
    
    private let logger: Logger
    
    private let notify: CommandResolver<Post, Void>
    
    private let permission: AuthPermissionResolver<Void>

    private let validate: Validator<PostInput>

    init(
        database: Database,
        logger: Logger,
        notify: CommandResolver<Post, Void>,
        permission: AuthPermissionResolver<Void>,
        validate: Validator<PostInput>
    ) {
        self.database = database
        self.logger = logger
        self.notify = notify
        self.permission = permission
        self.validate = validate
    }

    func execute(_ input: PostInput) async throws -> Post {
        let user = try await permission.grant()
        try validate(input)
        guard let type = input.type else {
            throw Abort(.badRequest, reason: "Choose a type: poem or essay.")
        }
        let post = Post(
            authorID: user.userID,
            content: input.body,
            language: input.language,
            state: input.state,
            summary: input.summary?.nonBlank,
            title: input.title,
            type: type
        )
        if post.state == .published {
            post.publishedAt = .now
        }
        try await post.save(on: database)
        notify(about: post)
        return post
    }
    
    private func notify(about post: Post) {
        guard post.state == .published else { return }
        Task.detached {
            try await notify(post)
        }
    }
}

extension CommandFactory<PostInput, Post> {

    static var createPost: Self {
        CommandFactory { request in
            CreatePostCommand(
                database: request.commandDB,
                logger: request.application.logger,
                notify: request.commands.notifications.post,
                permission: request.permissions.posts.create,
                validate: .post
            )
            .logged(logger: request.logger)
        }
    }
}
