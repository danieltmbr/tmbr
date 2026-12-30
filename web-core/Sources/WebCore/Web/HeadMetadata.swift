import Foundation
import TmbrCore

/// What search engines and link previews get to know about a page, rendered by `Shared/head`.
///
/// A page without metadata outputs no description, canonical URL or preview tags. Only set it for
/// content that is public: never for drafts, private items or editors.
public struct HeadMetadata: Encodable, Sendable {

    public struct Article: Sendable {

        let author: String

        let published: Date

        let modified: Date

        public init(author: String, published: Date, modified: Date) {
            self.author = author
            self.published = published
            self.modified = modified
        }
    }

    private static let siteName = "tmbr"

    private let author: String?

    private let canonicalURL: String

    private let description: String?

    /// Content of the `<title>` element.
    private let documentTitle: String

    private let imageURL: String

    private let language: String

    private let locale: String

    private let modified: String?

    private let published: String?

    /// JSON-LD, safe to embed in a `<script>` element.
    private let structuredData: String?

    private let title: String

    /// - Parameters:
    ///   - title: Title of the page without the site's name.
    ///   - documentTitle: Replaces the default `title | tmbr` in the browser tab and search results.
    ///   - path: Official path of the page without query, starting with a slash.
    ///   - siteURL: Public origin of the site. Must not come from the request, whose host can be anything.
    public init(
        title: String,
        documentTitle: String? = nil,
        description: String?,
        path: String,
        language: Language = .en,
        article: Article? = nil,
        siteURL: String
    ) throws {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let origin = siteURL.hasSuffix("/") ? String(siteURL.dropLast()) : siteURL
        let canonicalURL = origin + path
        let imageURL = origin + "/Assets/Images/share-default.png"
        self.author = article?.author
        self.canonicalURL = canonicalURL
        self.description = description
        self.documentTitle = documentTitle ?? "\(title) | \(Self.siteName)"
        self.imageURL = imageURL
        self.language = language.rawValue
        self.locale = switch language {
        case .en: "en_GB"
        case .hu: "hu_HU"
        }
        self.modified = article?.modified.ISO8601Format()
        self.published = article?.published.ISO8601Format()
        self.structuredData = try article.map { article in
            try BlogPosting(
                author: .init(name: article.author, url: origin + "/"),
                dateModified: article.modified,
                datePublished: article.published,
                description: description,
                headline: title,
                image: imageURL,
                inLanguage: language.rawValue,
                mainEntityOfPage: canonicalURL,
                url: canonicalURL
            ).script
        }
        self.title = title
    }
}

/// https://schema.org/BlogPosting
private struct BlogPosting: Encodable {

    struct Person: Encodable {
        let type = "Person"
        let name: String
        let url: String

        enum CodingKeys: String, CodingKey {
            case type = "@type", name, url
        }
    }

    let context = "https://schema.org"
    let type = "BlogPosting"
    let author: Person
    let dateModified: Date
    let datePublished: Date
    let description: String?
    let headline: String
    let image: String
    let inLanguage: String
    let mainEntityOfPage: String
    let url: String

    enum CodingKeys: String, CodingKey {
        case context = "@context", type = "@type"
        case author, dateModified, datePublished, description, headline, image, inLanguage, mainEntityOfPage, url
    }

    /// `<` is escaped so that no text can close the surrounding `<script>` element.
    var script: String {
        get throws {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            return String(decoding: try encoder.encode(self), as: UTF8.self)
                .replacingOccurrences(of: "<", with: "\\u003c")
        }
    }
}
