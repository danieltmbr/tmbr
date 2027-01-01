import TmbrCore
import Vapor
import WebCore

extension Request {

    /// Renders texts to HTML that keeps the place of their photos until they load.
    /// Pass every text of the page, so their photos are looked up at once.
    func markdownFormatter(for texts: [String]) async throws -> MarkdownFormatter {
        let keys = Dictionary(
            texts.flatMap(MarkdownFormatter.imageSources).compactMap { source in
                source.range(of: "/gallery/data/").map { (source, String(source[$0.upperBound...])) }
            },
            uniquingKeysWith: { first, _ in first }
        )
        guard !keys.isEmpty else { return .html }
        let sizes = try await commands.gallery.sizes(Array(Set(keys.values)))
        return .html(imageSizes: keys.compactMapValues { sizes[$0] })
    }
}
