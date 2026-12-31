import Foundation
import Vapor

struct MediaContentType: Hashable {
    let httpType: HTTPMediaType
    
    let fileExtension: String
    
    var contentType: String {
        httpType.serialize()
    }
    
    static let png = Self(httpType: .png, fileExtension: "png")
    
    static let jpeg = Self(httpType: .jpeg, fileExtension: "jpg")
    
    static let webp = Self(
        httpType: HTTPMediaType(type: "image", subType: "webp"),
        fileExtension: "webp"
    )
    
    static let gif = Self(httpType: .gif, fileExtension: "gif")
    
    static let svg = Self(
        httpType: HTTPMediaType(type: "image", subType: "svg+xml"),
        fileExtension: "svg"
    )
}

extension MediaContentType {

    /// Recognises an image by its content. `nil` when it isn't a supported image.
    init?(data: Data) {
        let bytes = [UInt8](data.prefix(12))
        if bytes.starts(with: [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) {
            self = .png
        } else if bytes.starts(with: [0xFF, 0xD8, 0xFF]) {
            self = .jpeg
        } else if bytes.starts(with: Array("GIF87a".utf8)) || bytes.starts(with: Array("GIF89a".utf8)) {
            self = .gif
        } else if bytes.starts(with: Array("RIFF".utf8)), bytes.dropFirst(8).elementsEqual("WEBP".utf8) {
            self = .webp
        } else if String(decoding: data, as: UTF8.self).isSVGDocument {
            self = .svg
        } else {
            return nil
        }
    }
}

private extension String {

    /// Whether the first element is `<svg>`, after an optional XML declaration, comments and doctype.
    var isSVGDocument: Bool {
        var rest = self[...]
        if rest.first == "\u{FEFF}" { rest.removeFirst() }
        let prologue = [("<?", "?>"), ("<!--", "-->"), ("<!DOCTYPE", ">")]
        while true {
            rest = rest.drop(while: \.isWhitespace)
            guard let (start, end) = prologue.first(where: { rest.hasPrefix($0.0) }) else { break }
            // A doctype can declare entities in brackets, which contain `>` themselves.
            let hasEntities = start == "<!DOCTYPE" && rest.prefix { $0 != ">" }.contains("[")
            guard let close = rest.range(of: hasEntities ? "]>" : end) else { return false }
            rest = rest[close.upperBound...]
        }
        guard rest.hasPrefix("<svg"), let next = rest.dropFirst(4).first else { return false }
        return next.isWhitespace || next == ">" || next == "/"
    }
}
