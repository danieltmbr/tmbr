import Foundation
import Vapor
import WebCore
import Logging
import Fluent
import WebAuth

struct RandomQuoteInput: Sendable {

    /// `nil` picks from every quote, including the ones in posts.
    let categoryIDs: Set<Int>?

    init(categoryIDs: Set<Int>? = nil) {
        self.categoryIDs = categoryIDs
    }
}

extension Command where Self == PlainCommand<RandomQuoteInput, Quote> {

    static func randomQuote(
        database: Database,
        permission: BasePermissionResolver<QueryBuilder<Quote>>
    ) -> Self {
        PlainCommand { input in
            let query = Quote
                .query(on: database)
                .with(\.$note) { note in
                    note.with(\.$attachment) { attachment in
                        attachment.with(\.$image)
                        attachment.with(\.$catalogueCategory)
                    }
                }
                .with(\.$post) { post in
                    post.with(\.$attachment) { attachment in
                        attachment.with(\.$image)
                        attachment.with(\.$catalogueCategory)
                    }
                }
                .sort(.sql(unsafeRaw: "RANDOM()"))
            if let categoryIDs = input.categoryIDs {
                query
                    .join(Note.self, on: \Quote.$note.$id == \Note.$id)
                    .join(Preview.self, on: \Note.$attachment.$id == \Preview.$id)
                    .filter(Preview.self, \.$catalogueCategory.$id ~~ categoryIDs)
            }
            query.limit(1)
            try await permission.grant(query)
            guard let quote = try await query.first() else {
                throw Abort(.notFound, reason: "No quote found")
            }
            return quote
        }
    }
}

extension CommandFactory<RandomQuoteInput, Quote> {

    static var randomQuote: Self {
        CommandFactory { request in
            .randomQuote(
                database: request.commandDB,
                permission: request.permissions.quotes.query
            )
            .logged(
                name: "Random Quote",
                logger: request.logger
            )
        }
    }
}
