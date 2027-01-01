import Fluent
import Foundation
import TmbrCore
import WebCore

extension Command where Self == PlainCommand<[String], [String: ImageSize]> {

    /// The sizes of stored images by key. They need no permission: whoever can read a text sees its photos.
    static func imageSizes(database: Database) -> Self {
        PlainCommand { keys in
            guard !keys.isEmpty else { return [:] }
            let images = try await Image.query(on: database).filter(\.$key ~~ keys).all()
            return Dictionary(images.map { image in
                (image.key, ImageSize(width: Double(image.size.width), height: Double(image.size.height)))
            }, uniquingKeysWith: { first, _ in first })
        }
    }
}

extension CommandFactory<[String], [String: ImageSize]> {

    static var imageSizes: Self {
        CommandFactory { request in
            .imageSizes(database: request.commandDB)
                .logged(name: "Image Sizes", logger: request.logger)
        }
    }
}
