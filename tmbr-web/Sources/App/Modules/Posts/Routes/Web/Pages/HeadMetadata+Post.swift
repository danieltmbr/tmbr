import Vapor
import WebCore
import TmbrCore

extension HeadMetadata {

    /// `nil` for drafts, which must not be described to anyone but their author.
    init?(post: Post, author: String) throws {
        guard post.state == .published else { return nil }
        let published = post.publishedAt ?? post.createdAt
        try self.init(
            title: post.title,
            description: post.description,
            path: "/posts/\(try post.requireID())",
            language: post.language,
            article: Article(
                author: author,
                published: published,
                modified: max(published, post.updatedAt ?? published)
            ),
            siteURL: Environment.webApp.startURL
        )
    }

    /// The home page, which also answers at `/posts`.
    static func home() throws -> Self {
        try Self(
            title: "tmbr",
            documentTitle: "tmbr – Poems and essays by Daniel Tombor",
            description: "Personal blog of Daniel Tombor: Hungarian poems, English essays, and notes on books, music, films and podcasts.",
            path: "/",
            siteURL: Environment.webApp.startURL
        )
    }
}

extension Post {
    /// Description for search results, link previews and feeds. Without one of its own, a post is
    /// described by its first two lines, so that a short poem isn't given away in full.
    var description: String? {
        summary?.nonBlank ?? MarkdownFormatter.excerpt(maxLines: 2).format(content).nonBlank
    }
}
