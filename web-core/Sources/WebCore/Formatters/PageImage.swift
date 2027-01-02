import TmbrCore

/// What a page shows for an image in a text.
public struct PageImage: Sendable {

    /// The address to load, which can be a smaller version of the image.
    public let source: String

    public let size: ImageSize

    public init(source: String, size: ImageSize) {
        self.source = source
        self.size = size
    }
}
