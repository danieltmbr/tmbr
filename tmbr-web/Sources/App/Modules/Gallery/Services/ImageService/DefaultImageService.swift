import Vapor
import Foundation
import NIOFoundationCompat

actor DefaultImageService: ImageService {
    
    private let allowedMediaTypes: [MediaContentType]
    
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

        let uuid = UUID().uuidString
        let fileName = "\(uuid).\(mediaType.fileExtension)"

        try await storage.store(
            data: imageData,
            contentType: mediaType.contentType,
            name: fileName
        )

        let thumbnailFileName: String
        if (mediaType == .jpeg || mediaType == .png), let thumbnailData = resizer.resize(imageData) {
            thumbnailFileName = "thumbnail-\(uuid).png"
            try await storage.store(
                data: thumbnailData,
                contentType: HTTPMediaType.png.serialize(),
                name: thumbnailFileName
            )
        } else {
            thumbnailFileName = fileName
        }

        let pixels = resizer.dimensions(of: imageData)
        let isOnItsSide = ImageOrientation(jpeg: imageData)?.swapsSides ?? false
        return ImageMetadata(
            key: fileName,
            thumbnailKey: thumbnailFileName,
            size: isOnItsSide ? CGSize(width: pixels.height, height: pixels.width) : pixels
        )
    }
}
