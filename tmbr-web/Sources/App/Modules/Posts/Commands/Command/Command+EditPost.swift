import Foundation
import Vapor
import WebCore
import Logging
import Fluent
import WebAuth
import TmbrCore

struct EditPostCommand: Command {
    
    private let database: Database
    
    private let logger: Logger
    
    private let notify: CommandResolver<Post, Void>

    private let permission: AuthPermissionResolver<Post>

    private let validate: Validator<PostInput>
    
    init(
        database: Database,
        logger: Logger,
        notify: CommandResolver<Post, Void>,
        permission: AuthPermissionResolver<Post>,
        validate: Validator<PostInput>
    ) {
        self.database = database
        self.logger = logger
        self.notify = notify
        self.permission = permission
        self.validate = validate
    }
    
    func execute(_ edit: EditPostInput) async throws -> Post {
        guard let post = try await Post.find(edit.id, on: database) else {
            throw Abort(.notFound)
        }
        try await permission.grant(post)
        let input = edit.parameters
        try validate(input)
        post.title = input.title
        post.content = input.body
        post.language = input.language
        post.state = input.state
        if let summary = input.summary {
            post.summary = summary.nonBlank
        }
        if let type = input.type {
            post.type = type
        }
        if post.state == .published && post.publishedAt == nil {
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

extension CommandFactory<EditPostInput, Post> {
    
    static var editPost: Self {
        CommandFactory { request in
            EditPostCommand(
                database: request.commandDB,
                logger: request.application.logger,
                notify: request.commands.notifications.post,
                permission: request.permissions.posts.edit,
                validate: .post
            )
            .logged(logger: request.logger)
        }
    }
}
