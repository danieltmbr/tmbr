import Foundation
import Vapor
import WebCore
import Fluent
import WebAuth

extension Command where Self == PlainCommand<String, User> {

    static func setDisplayName(
        database: Database,
        permission: AuthPermissionResolver<Void>,
        validate: Validator<String> = .displayName
    ) -> Self {
        PlainCommand { displayName in
            let user = try await permission.grant().user
            let name = displayName
                .components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }
                .joined(separator: " ")
            try validate(name)
            user.displayName = name
            try await user.save(on: database)
            return user
        }
    }
}

extension Validator<String> {

    static let displayNameMaximumLength = 50

    /// Expects whitespace already collapsed.
    static var displayName: Self {
        Validator { name in
            guard !name.isEmpty else {
                throw Abort(.badRequest, reason: "Please enter a display name.")
            }
            guard name.count <= displayNameMaximumLength else {
                throw Abort(.badRequest, reason: "A display name can be at most \(displayNameMaximumLength) characters long.")
            }
        }
    }
}

extension CommandFactory<String, User> {

    static var setDisplayName: Self {
        CommandFactory { request in
            .setDisplayName(
                database: request.commandDB,
                permission: request.permissions.auth.displayName
            )
            .logged(name: "Set Display Name", logger: request.logger)
        }
    }
}
