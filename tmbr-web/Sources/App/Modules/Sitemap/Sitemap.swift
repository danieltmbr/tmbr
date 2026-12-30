import Vapor
import WebCore

/// `/sitemap.xml`: the pages search engines are asked to index. Announced in `Public/robots.txt`.
struct Sitemap: Module {

    func configure(_ app: Vapor.Application) async throws {}

    func boot(_ routes: RoutesBuilder) async throws {
        routes.get("sitemap.xml", page: .sitemap)
    }
}

extension Module where Self == Sitemap {
    static var sitemap: Self {
        Sitemap()
    }
}
