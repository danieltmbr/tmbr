import Foundation
import Vapor
import WebCore
import Logging
import Fluent
import WebAuth
import TmbrCore

struct SearchNotesInput: Sendable {

    let term: String?

    let categoryIDs: Set<Int>?

    let categorySlug: String?

    let languages: Set<String>?

    /// "Return only notes created before this date" — used for cursor-based pagination.
    let before: Date?

    /// Maximum number of notes to return; `nil` means no limit.
    let limit: Int?

    init(
        term: String? = nil,
        categoryIDs: Set<Int>? = nil,
        categorySlug: String? = nil,
        languages: Set<String>? = nil,
        before: Date? = nil,
        limit: Int? = nil
    ) {
        self.term = term
        self.categoryIDs = categoryIDs
        self.categorySlug = categorySlug
        self.languages = languages
        self.before = before
        self.limit = limit
    }
}

extension Command where Self == PlainCommand<SearchNotesInput, [Note]> {
    static func searchNote(
        database: Database,
        permission: BasePermissionResolver<QueryBuilder<Note>>
    ) -> Self {
        PlainCommand { input in
            guard let term = input.term?.trimmed, !term.isEmpty else {
                return []
            }
            let query = Note
                .query(on: database)
                .join(Preview.self, on: \Note.$attachment.$id == \Preview.$id)
                .with(\.$attachment) { preview in
                    preview
                        .with(\.$image)
                        .with(\.$catalogueCategory)
                }
                .with(\.$author)
                .with(\.$quotes)
                .filter(\.$language ~~? input.languages.map { $0.compactMap(Language.init(rawValue:)) })
                .filter(\.$body, contains: term)
                .sort(\Note.$createdAt, .descending)
            if let categoryIDs = input.categoryIDs {
                query.filter(Preview.self, \.$catalogueCategory.$id ~~ categoryIDs)
            }
            if let categorySlug = input.categorySlug {
                query
                    .join(CatalogueCategory.self, on: \CatalogueCategory.$id == \Preview.$catalogueCategory.$id)
                    .filter(CatalogueCategory.self, \.$slug == categorySlug)
            }
            if let before = input.before { query.filter(\.$createdAt < before) }
            if let limit = input.limit { query.limit(limit) }
            try await permission.grant(query)
            return try await query.all()
        }
    }
}

extension CommandFactory<SearchNotesInput, [Note]> {
    
    static var searchNote: Self {
        CommandFactory { request in
            .searchNote(
                database: request.commandDB,
                permission: request.permissions.notes.query
            )
            .logged(
                name: "Search Note",
                logger: request.logger
            )
        }
    }
}
