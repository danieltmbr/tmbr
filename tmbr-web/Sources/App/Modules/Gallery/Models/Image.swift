import Fluent
import Vapor
import Foundation
import WebAuth
import TmbrCore

final class Size: Fields, @unchecked Sendable, Codable {

    @Field(key: "width")
    fileprivate(set) var width: Int
    
    @Field(key: "height")
    fileprivate(set) var height: Int
    
    init() {
        self.width = 0
        self.height = 0
    }

    init(
        width: Int,
        height: Int
    ) {
        self.width = width
        self.height = height
    }
}

final class Image: Model, @unchecked Sendable {
    static let schema = "gallery"
    
    @ID(custom: "id", generatedBy: .database)
    var id: Int?
    
    @OptionalField(key: "alt")
    var alt: String?
    
    @Field(key: "key")
    private(set) var key: String
    
    @Field(key: "thumbnail_key")
    private(set) var thumbnailKey: String

    /// A smaller version for pages. `nil` when the image itself is small enough.
    @OptionalField(key: "page_key")
    private(set) var pageKey: String?
    
    @Group(key: "size")
    private(set) var size: Size
    
    @Parent(key: "owner_id")
    private(set) var owner: User
    
    @Timestamp(key: "uploaded_at", on: .create)
    private(set) var uploadedAt: Date?

    @OptionalField(key: "source_url")
    var sourceURL: String?

    /// Where the site serves the file. Relative to the origin of the site, so it is valid on any host:
    /// whatever is read outside the site adds the address, such as the native app and the feeds.
    var path: String { "/gallery/data/\(key)" }

    /// Where the site serves the thumbnail. See `path`.
    var thumbnailPath: String { "/gallery/data/\(thumbnailKey)" }

    /// Where the site serves the smaller version for pages, if there is one. See `path`.
    var pagePath: String? { pageKey.map { "/gallery/data/\($0)" } }

    /// The key in an address of the site, either a path or a full address. See `path`.
    static func key(inAddress address: String) -> String? {
        address.range(of: "/gallery/data/").map { String(address[$0.upperBound...]) }
    }

    init() {}

    convenience init(
        id: Int? = nil,
        alt: String?,
        key: String,
        thumbnailKey: String,
        pageKey: String? = nil,
        width: Int,
        height: Int,
        ownerID: UserID,
        uploadedAt: Date? = nil,
        sourceURL: String? = nil
    ) {
        self.init(
            id: id,
            alt: alt,
            key: key,
            thumbnailKey: thumbnailKey,
            pageKey: pageKey,
            size: CGSize(width: width, height: height),
            ownerID: ownerID,
            sourceURL: sourceURL
        )
    }

    init(
        id: Int? = nil,
        alt: String?,
        key: String,
        thumbnailKey: String,
        pageKey: String? = nil,
        size: CGSize,
        ownerID: UserID,
        uploadedAt: Date? = nil,
        sourceURL: String? = nil
    ) {
        self.id = id
        self.alt = alt
        self.key = key
        self.thumbnailKey = thumbnailKey
        self.pageKey = pageKey
        self.size = Size(width: Int(size.width), height: Int(size.height))
        self.$owner.id = ownerID
        self.uploadedAt = uploadedAt
        self.sourceURL = sourceURL
    }

    var metadata: ImageMetadata {
        ImageMetadata(
            key: key,
            thumbnailKey: thumbnailKey,
            pageKey: pageKey,
            size: CGSize(width: size.width, height: size.height)
        )
    }

    func update(_ metadata: ImageMetadata) {
        key = metadata.key
        thumbnailKey = metadata.thumbnailKey
        pageKey = metadata.pageKey
        size.width = Int(metadata.size.width)
        size.height = Int(metadata.size.height)
    }
}
