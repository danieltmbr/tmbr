import Foundation
import WebCore
import TmbrCore

extension Commands {
    var gallery: Commands.Gallery.Type { Commands.Gallery.self }
}

extension Commands {
    struct Gallery: CommandCollection, Sendable {

        let add: CommandFactory<AddImageInput, Image>

        let addFromURL: CommandFactory<AddImageFromURLInput, Image>

        let delete: CommandFactory<ImageID, Void>

        let edit: CommandFactory<EditImageInput, Image>

        let fetch: CommandFactory<FetchParameters<ImageID>, Image>

        let list: CommandFactory<Void, [Image]>

        let lookup: CommandFactory<String, Image?>

        let resource: CommandFactory<String, ImageResource>

        let sizes: CommandFactory<[String], [String: ImageSize]>

        init(
            add: CommandFactory<AddImageInput, Image> = .addImage,
            addFromURL: CommandFactory<AddImageFromURLInput, Image> = .addImageFromURL,
            delete: CommandFactory<ImageID, Void> = .deleteImage,
            edit: CommandFactory<EditImageInput, Image> = .editImage,
            fetch: CommandFactory<FetchParameters<ImageID>, Image> = .fetchImage,
            list: CommandFactory<Void, [Image]> = .listImages,
            lookup: CommandFactory<String, Image?> = .lookupImage,
            resource: CommandFactory<String, ImageResource> = .fetchResource,
            sizes: CommandFactory<[String], [String: ImageSize]> = .imageSizes
        ) {
            self.add = add
            self.addFromURL = addFromURL
            self.delete = delete
            self.edit = edit
            self.fetch = fetch
            self.list = list
            self.lookup = lookup
            self.resource = resource
            self.sizes = sizes
        }
    }
}


