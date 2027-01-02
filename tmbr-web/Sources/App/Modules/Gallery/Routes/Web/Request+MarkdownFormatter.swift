import TmbrCore
import Vapor
import WebCore

extension Request {

    /// Renders texts to HTML that shows the page version of their photos, and keeps their place until they load.
    /// Pass every text of the page, so their photos are looked up at once.
    func markdownFormatter(for texts: [String]) async throws -> MarkdownFormatter {
        let keys = Dictionary(
            texts.flatMap(MarkdownFormatter.imageSources).compactMap { source in
                source.range(of: "/gallery/data/").map { (source, String(source[$0.upperBound...])) }
            },
            uniquingKeysWith: { first, _ in first }
        )
        guard !keys.isEmpty else { return .html }
        let images = Dictionary(
            try await commands.gallery.stored(Array(Set(keys.values))).map { ($0.key, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        return .html(images: keys.reduce(into: [:]) { result, entry in
            let (source, key) = entry
            guard let image = images[key] else { return }
            result[source] = PageImage(
                source: image.pagePath ?? source,
                size: ImageSize(width: Double(image.size.width), height: Double(image.size.height))
            )
        })
    }
}
