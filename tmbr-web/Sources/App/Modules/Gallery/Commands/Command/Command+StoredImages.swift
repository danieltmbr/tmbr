import Fluent
import Foundation
import WebCore

extension Command where Self == PlainCommand<[String], [Image]> {

    /// Images by their keys, to show them in a text. It needs no permission: whoever can read a text
    /// sees its photos. Only use it for what the page shows anyway.
    static func storedImages(database: Database) -> Self {
        PlainCommand { keys in
            guard !keys.isEmpty else { return [] }
            return try await Image.query(on: database).filter(\.$key ~~ keys).all()
        }
    }
}

extension CommandFactory<[String], [Image]> {

    static var storedImages: Self {
        CommandFactory { request in
            .storedImages(database: request.commandDB)
                .logged(name: "Stored Images", logger: request.logger)
        }
    }
}
