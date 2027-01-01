import Foundation
@preconcurrency import Markdown

/// Replaces the images of a document with their HTML. `HTMLFormatter` leaves out the description,
/// so screen readers would get nothing.
struct ImageRenderer: MarkupRewriter {

    mutating func visitImage(_ image: Image) -> Markup? {
        var attributes = [
            ("src", image.source ?? ""),
            ("alt", description(of: image)),
        ]
        if let title = image.title, !title.isEmpty {
            attributes.append(("title", title))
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
