import Foundation
@preconcurrency import Markdown

/// Replaces the images of a document with their HTML. `HTMLFormatter` leaves out the description,
/// so screen readers would get nothing.
struct ImageRenderer: MarkupRewriter {

    /// By the address in the text. The browser keeps the place of these images, and only loads them
    /// when they are about to be seen.
    let images: [String: PageImage]

    mutating func visitImage(_ image: Image) -> Markup? {
        let source = image.source ?? ""
        let pageImage = images[source]
        var attributes = [
            ("src", pageImage?.source ?? source),
            ("alt", description(of: image)),
        ]
        if let title = image.title, !title.isEmpty {
            attributes.append(("title", title))
        }
        if let size = pageImage?.size, size.width >= 1, size.height >= 1 {
            let (width, height) = (Int(size.width), Int(size.height))
            attributes += [
                ("width", "\(width)"),
                ("height", "\(height)"),
                ("style", "--ratio: \(width) / \(height)"), // the stylesheet limits the height with it
                ("loading", "lazy"),
            ]
        }
        if let pageImage, pageImage.source != source {
            attributes.append(("data-original", source)) // for the photo viewer
        }
        let html = attributes.map { " \($0)=\"\($1.escapedForHTML)\"" }.joined()
        return InlineHTML("<img\(html) />")
    }

    /// Uploads used to get the name of their file as description, which means nothing when it is read out.
    private func description(of image: Image) -> String {
        let text = image.plainText
        let fileName = image.source?.split(separator: "/").last.map(String.init)
        let isFileName = text == fileName || text == fileName?.removingPercentEncoding
        return isFileName || text.isCameraFileName ? "" : text
    }
}

private extension String {

    /// Whether this is a name cameras give, such as `IMG_2881`, `DSC01234` or `PXL_20260101_101112`.
    var isCameraFileName: Bool {
        range(of: #"^[A-Za-z]{2,5}[_-]?[A-Za-z]?\d{3,}[\w-]*(\.\w+)?$"#, options: .regularExpression) != nil
    }

    var escapedForHTML: String {
        replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }
}
