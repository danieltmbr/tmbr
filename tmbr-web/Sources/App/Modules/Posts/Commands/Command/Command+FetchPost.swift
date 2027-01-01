import Vapor
import WebCore
import TmbrCore

extension CommandFactory<FetchParameters<PostID>, Post> {

    static var fetchPost: Self {
        CommandFactory { request in
            PlainCommand.fetch(
                database: request.commandDB,
                readPermission: request.permissions.posts.access,
                writePermission: request.permissions.posts.edit,
                load: \.$attachment, \.$quotes
            )
            .logged(name: "Fetch Post", logger: request.logger)
        }
    }
}
