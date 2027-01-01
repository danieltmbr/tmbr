import Vapor
import WebCore
import TmbrCore

extension CommandFactory<FetchParameters<ImageID>, Image> {

    static var fetchImage: Self {
        CommandFactory { request in
            PlainCommand.fetch(
                database: request.commandDB,
                readPermission: request.permissions.gallery.access,
                writePermission: request.permissions.gallery.edit
            )
            .logged(name: "Fetch Image", logger: request.logger)
        }
    }
}
