import Vapor
import Foundation

struct ImageMetadata: Sendable {
    let key: String

    let thumbnailKey: String

    /// A smaller version for pages. `nil` when the image itself is small enough.
    let pageKey: String?

    /// The size it is shown at, which can have the sides of its pixels swapped.
    let size: CGSize

    /// Everything that is stored for the image.
    var keys: Set<String> { Set([key, thumbnailKey, pageKey].compactMap(\.self)) }
}

protocol ImageService: Sendable {

    func contentType(for key: String) async throws -> MediaContentType

    func delete(_ key: String) async throws

    func image(for key: String) async throws -> Data

    /// The image's type is read from its content, whatever type the sender declared.
    func store(_ data: Data) async throws -> ImageMetadata

    /// For photos that were stored before there were page versions.
    func makePageVersion(of image: ImageMetadata) async throws -> ImageMetadata
}
