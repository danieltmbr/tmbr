import Foundation
import TmbrCore

extension ImageResponse {

    init(image: Image) {
        self.init(
            id: image.id,
            alt: image.alt,
            path: image.path,
            thumbnailPath: image.thumbnailPath,
            size: ImageSize(width: Double(image.size.width), height: Double(image.size.height)),
            uploadedAt: image.uploadedAt ?? .now
        )
    }
}
