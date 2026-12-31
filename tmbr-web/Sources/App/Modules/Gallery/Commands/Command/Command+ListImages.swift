import Foundation
import Vapor
import WebCore
import Logging
import Fluent
import WebAuth

extension Command where Self == PlainCommand<Void, [Image]> {

    static func listImages(
        database: Database,
        permission: AuthPermissionResolver<QueryBuilder<Image>>
    ) -> Self {
        PlainCommand {
            let query = Image.query(on: database)
                .sort(\.$uploadedAt, .descending)
            try await permission.grant(query)
            return try await query.all()
        }
    }
}

extension CommandFactory<Void, [Image]> {
    
    static var listImages: Self {
        CommandFactory { request in
            .listImages(
                database: request.commandDB,
                permission: request.permissions.gallery.list
            )
            .logged(name: "List images", logger: request.logger)
        }
    }
}
