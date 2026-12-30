import Vapor
import WebCore
import Fluent
import TmbrCore

extension Template where Model == RSSViewModel {
    static let rss = Template(name: "rss")
}

extension Page {

    /// Full-text feed of the published posts, in one language or in all of them.
    /// The output is the same for everyone: neither the session nor the language cookie matters.
    static func rss(
        title: String,
        description: String,
        language: Language? = nil,
        path: String
    ) -> Self {
        Page { request in
            let posts = try await Post.query(on: request.commandDB)
                .published()
                .languages(language.map { [$0] })
                .sort(\.$publishedAt, .descending)
                .with(\.$author)
                .all()
            let model = try RSSViewModel(
                title: title,
                description: description,
                language: language,
                path: path,
                posts: posts,
                siteURL: Environment.webApp.startURL
            )
            let view = try await Template.rss.render(model, with: request.view)
            return Response(xml: view, contentType: "application/rss+xml; charset=utf-8")
        }
    }
}

extension Response {
    convenience init(xml view: View, contentType: String) {
        var headers = HTTPHeaders()
        headers.replaceOrAdd(name: .contentType, value: contentType)
        self.init(status: .ok, headers: headers, body: Body(buffer: view.data))
    }
}
