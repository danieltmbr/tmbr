import WebAuth
import Fluent
import Vapor
import WebCore
import TmbrCore

/// Comments on posts and catalogue items.
///
/// Must be registered after `.posts` and `.catalogue`: its migration references their tables.
struct Comments: Module {

    private let permissions: PermissionScopes.Comments

    private let commands: Commands.Comments

    init(
        permissions: PermissionScopes.Comments,
        commands: Commands.Comments
    ) {
        self.permissions = permissions
        self.commands = commands
    }

    func configure(_ app: Vapor.Application) async throws {
        app.migrations.add(CreateComment())
        app.migrations.add(KeepCommentsOfDeletedUsers())
        try await app.permissions.add(scope: permissions)
        try await app.commands.add(collection: commands)
    }

    func boot(_ routes: RoutesBuilder) async throws {
        try routes.register(collection: CommentsAPIController())
        try routes
            .grouped(RecoverMiddleware())
            .register(collection: CommentsWebController())
    }
}

extension Module where Self == Comments {
    static var comments: Self {
        Comments(
            permissions: PermissionScopes.Comments(),
            commands: Commands.Comments()
        )
    }
}
