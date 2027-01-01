import Vapor
import Foundation
import NIOFoundationCompat

actor DefaultImageService: ImageService {
    
    private let allowedMediaTypes: [MediaContentType]
    
    /// Text is 600 px wide, and most screens have two pixels for each.
    private let pageLimit = CGSize(width: 1200, height: 1600)

    private let resizer: ImageResizer
    
    private let storage: FileStorage
    
    init(
        allowedMediaTypes: [MediaContentType],
        resizer: ImageResizer,
        storage: FileStorage
    ) {
        self.allowedMediaTypes = allowedMediaTypes
        self.resizer = resizer
        self.storage = storage
    }
    
    init(
        allowedMediaTypes: [MediaContentType] = [.png, .jpeg, .webp, .gif, .svg],
        storage: FileStorage
    ) {
        #if os(Linux)
        self.init(
            allowedMediaTypes: allowedMediaTypes,
            resizer: CImageResizer(),
            storage: storage
        )
        #else
        self.init(
            allowedMediaTypes: allowedMediaTypes,
            resizer: CGImageResizer(),
            storage: storage
        )
        #endif
    }
    
    func contentType(for name: String) async throws -> MediaContentType {
        guard let fileExtension = name.split(separator: ".").last,
              let contentType = allowedMediaTypes.first(where: { $0.fileExtension == fileExtension }) else {
            throw Abort(.unsupportedMediaType, reason: "Unsupported image content type")
        }
        return contentType
    }
    
    func delete(_ name: String) async throws {
        try await storage.delete(name: name)
    }
    
    func image(for name: String) async throws -> Data {
        try await storage.file(named: name)
    }
    
    func store(_ imageData: Data) async throws -> ImageMetadata {
        guard let mediaType = MediaContentType(data: imageData), allowedMediaTypes.contains(mediaType) else {
            throw Abort(.unsupportedMediaType, reason: "Unsupported image content type")
        }

        let fileName = "\(UUID().uuidString).\(mediaType.fileExtension)"

        try await storage.store(
            data: imageData,
            contentType: mediaType.contentType,
            name: fileName
        )

        let pageData = needsPageVersion(imageData) ? resizer.photo(imageData, fitting: pageLimit) : nil
        return ImageMetadata(
            key: fileName,
            thumbnailKey: try await storeThumbnail(of: pageData ?? imageData) ?? fileName,
            pageKey: try await storePageVersion(pageData),
            size: shownSize(of: imageData)
        )
    }

    func makePageVersion(of image: ImageMetadata) async throws -> ImageMetadata {
        let imageData = try await storage.file(named: image.key)
        guard needsPageVersion(imageData) else { return image }
        guard let pageData = resizer.photo(imageData, fitting: pageLimit) else {
            throw Abort(.unprocessableEntity, reason: "The photo couldn't be read.")
        }
        // Thumbnails used to ignore the orientation. The new one needs a new name, because browsers keep files for a year.
        let thumbnailKey = ImageOrientation(of: imageData).isUpright ? nil : try await storeThumbnail(of: pageData)
        return ImageMetadata(
            key: image.key,
            thumbnailKey: thumbnailKey ?? image.thumbnailKey,
            pageKey: try await storePageVersion(pageData),
            size: shownSize(of: imageData)
        )
    }

    private func shownSize(of imageData: Data) -> CGSize {
        ImageOrientation(of: imageData).upright(resizer.dimensions(of: imageData))
    }

    /// Large photos, and those on their side: thumbnails are made from the page version, and don't know the orientation.
    private func needsPageVersion(_ imageData: Data) -> Bool {
        guard MediaContentType(data: imageData) == .jpeg else { return false }
        let size = shownSize(of: imageData)
        return size.width > pageLimit.width || size.height > pageLimit.height || !ImageOrientation(of: imageData).isUpright
    }

    private func storePageVersion(_ data: Data?) async throws -> String? {
        guard let data else { return nil }
        let name = "page-\(UUID().uuidString).\(MediaContentType.jpeg.fileExtension)"
        try await storage.store(data: data, contentType: MediaContentType.jpeg.contentType, name: name)
        return name
    }

    private func storeThumbnail(of imageData: Data) async throws -> String? {
        let mediaType = MediaContentType(data: imageData)
        guard mediaType == .jpeg || mediaType == .png, let data = resizer.resize(imageData) else { return nil }
        let name = "thumbnail-\(UUID().uuidString).png"
        try await storage.store(data: data, contentType: MediaContentType.png.contentType, name: name)
        return name
    }
}
