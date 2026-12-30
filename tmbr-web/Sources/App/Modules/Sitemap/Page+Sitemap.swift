import Vapor
import WebCore
import Fluent

struct SitemapViewModel: Encodable {

    struct Entry: Encodable {

        fileprivate let url: String

        fileprivate let modified: String?
    }

    private let entries: [Entry]

    init(posts: [Post], siteURL: String) throws {
        let dates = posts.map { $0.updatedAt ?? $0.publishedAt ?? $0.createdAt }
        let home = Entry(url: siteURL + "/", modified: dates.max()?.ISO8601Format())
        self.entries = try [home] + zip(posts, dates).map { post, date in
            Entry(url: "\(siteURL)/posts/\(try post.requireID())", modified: date.ISO8601Format())
        }
    }
}

extension Template where Model == SitemapViewModel {
    static let sitemap = Template(name: "sitemap")
}

extension Page {
    /// The home page and every published post, regardless of who asks.
    static var sitemap: Self {
        Page { request in
            let posts = try await Post.query(on: request.commandDB)
                .published()
                .sort(\.$publishedAt, .descending)
                .all()
            let model = try SitemapViewModel(posts: posts, siteURL: Environment.webApp.startURL)
            let view = try await Template.sitemap.render(model, with: request.view)
            return Response(xml: view, contentType: "application/xml; charset=utf-8")
        }
    }
}
