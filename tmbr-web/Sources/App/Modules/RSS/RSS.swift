import Vapor
import WebCore
import Fluent
import TmbrCore

struct RSS: Module {
    
    func configure(_ app: Vapor.Application) async throws {}
    
    func boot(_ routes: RoutesBuilder) async throws {
        routes.get("rss.xml", page: .rss())
        for language in Language.allCases {
            routes.get("rss-\(language.rawValue).xml", page: .rss(language))
        }
    }
}

extension Module where Self == RSS {
    static var rss: Self {
        RSS()
    }
}
