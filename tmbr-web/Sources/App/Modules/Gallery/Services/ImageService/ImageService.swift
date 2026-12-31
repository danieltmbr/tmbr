import Vapor
import Foundation

struct ImageMetadata: Sendable {
    let key: String

    let thumbnailKey: String
    
    let size: CGSize
}

protocol ImageService: Sendable {

    func contentType(for key: String) async throws -> MediaContentType

    func delete(_ key: String) async throws

    func image(for key: String) async throws -> Data

    /// The image's type is read from its content, whatever type the sender declared.
    func store(_ data: Data) async throws -> ImageMetadata
}
