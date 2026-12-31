import Foundation
import Vapor
import WebCore
import Logging
import Fluent
import TmbrCore

struct ListPostsInput: Sendable {
    let term: String?
    /// `nil` means every type.
    let types: Set<PostType>?
    let page: PageInput?
}

extension Command where Self == PlainCommand<ListPostsInput, [Post]> {

    static func listPosts(database: Database, preferredLanguages: Set<String>?) -> Self {
        PlainCommand { input in
            let languages = preferredLanguages?.compactMap(Language.init(rawValue:))
            var query = Post.query(on: database)
                .published()
                .languages(languages)
                .filter(\.$type ~~? input.types)

            if let term = input.term?.nonBlank {
                query = query.group(.or) { group in
                    group.filter(\.$title, contains: term)
                    group.filter(\.$content, contains: term)
                }
            }

            query = query
                .with(\.$author)
                .with(\.$attachment) { attachment in attachment.with(\.$image) }
                .with(\.$quotes)

            if let page = input.page {
                query.sort(\.$createdAt, .descending)
                query.page(page)
            } else {
                query = query.sort(\.$publishedAt, .descending)
            }

            return try await query.all()
        }
    }
}

extension CommandFactory<ListPostsInput, [Post]> {

    static var listPosts: Self {
        CommandFactory { request in
            .listPosts(database: request.commandDB, preferredLanguages: request.languagePreference)
            .logged(name: "List posts", logger: request.logger)
        }
    }
}
