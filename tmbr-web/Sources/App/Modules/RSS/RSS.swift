import Vapor
import WebCore
import Fluent

struct RSS: Module {
    
    func configure(_ app: Vapor.Application) async throws {}
    
    func boot(_ routes: RoutesBuilder) async throws {
        routes.get("rss.xml", page: .rss(
            title: "tmbr",
            description: "Poems and essays by Daniel Tombor",
            path: "/rss.xml"
        ))
        routes.get("rss-en.xml", page: .rss(
            title: "tmbr – English",
            description: "English posts by Daniel Tombor",
            language: .en,
            path: "/rss-en.xml"
        ))
        routes.get("rss-hu.xml", page: .rss(
            title: "tmbr – magyar",
            description: "Tombor Dániel magyar nyelvű írásai",
            language: .hu,
            path: "/rss-hu.xml"
        ))
    }
}

extension Module where Self == RSS {
    static var rss: Self {
        RSS()
    }
}
