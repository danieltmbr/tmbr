import Foundation
import TmbrCore
import WebCore

struct RSSViewModel: Encodable {

    struct Item: Encodable {

        private let author: String

        private let content: String

        private let description: String?

        private let publishDate: String

        private let title: String

        private let url: String

        init(
            post: Post,
            siteURL: String,
            markdownFormatter: MarkdownFormatter = .feed,
            nameFormatter: NameFormatter = .author
        ) throws {
            self.author = nameFormatter.format(
                givenName: post.author.firstName,
                familyName: post.author.lastName
            ).validXML
            self.content = markdownFormatter.format(post.content).validXML
            self.description = post.description?.validXML
            self.publishDate = (post.publishedAt ?? post.createdAt).formatted(.rfc822)
            self.title = post.title.trimmed.validXML
            self.url = "\(siteURL)/posts/\(try post.requireID())"
        }
    }

    private let description: String

    private let feedURL: String

    private let language: String?

    private let posts: [Item]

    private let title: String

    private let url: String

    init(posts: [Post], language: Language?, siteURL: String) throws {
        self.description = switch language {
        case nil: "Poems and essays by Daniel Tombor"
        case .en: "English posts by Daniel Tombor"
        case .hu: "Tombor Dániel magyar nyelvű írásai"
        }
        self.feedURL = siteURL + (language.map { "/rss-\($0.rawValue).xml" } ?? "/rss.xml")
        self.language = language?.rawValue
        self.posts = try posts.map { try Item(post: $0, siteURL: siteURL) }
        self.title = switch language {
        case nil: "tmbr"
        case .en: "tmbr – English"
        case .hu: "tmbr – magyar"
        }
        self.url = siteURL
    }
}

private extension String {
    /// Drops the control characters XML 1.0 doesn't allow; a single one makes the whole feed unreadable.
    var validXML: String {
        String(String.UnicodeScalarView(unicodeScalars.filter { scalar in
            switch scalar.value {
            case 0x9, 0xA, 0xD: true
            case ..<0x20, 0xFFFE, 0xFFFF: false
            default: true
            }
        }))
    }
}
