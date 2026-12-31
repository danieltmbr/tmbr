import Foundation
import WebCore
import Fluent
import WebAuth

struct BookSearchResult: Sendable {

    let previews: [Preview]

    let noteMatches: [Preview]
}

extension Command where Self == PlainCommand<String?, BookSearchResult> {

    static func searchBooks(
        database: Database,
        permission: BasePermissionResolver<QueryBuilder<Preview>>,
        noteSearch: CommandResolver<NoteQueryPayload, [Note]>
    ) -> Self {
        PlainCommand { term in
            let query = Preview.query(on: database)
                .with(\.$image)
                .join(CatalogueCategory.self, on: \CatalogueCategory.$id == \Preview.$catalogueCategory.$id)
                .filter(CatalogueCategory.self, \.$slug == Book.previewType)
                .join(Book.self, on: \Book.$preview.$id == \Preview.$id)
                .sort(\.$createdAt, .descending)

            if let searchTerm = term?.nonBlank {
                query.group(.or) { group in
                    group.filter(Book.self, \.$title, contains: searchTerm)
                    group.filter(Book.self, \.$author, contains: searchTerm)
                    group.filter(Book.self, \.$genre, contains: searchTerm)
                }
            }

            try await permission.grant(query)

            async let previewsTask = query.all()
            async let notesTask = noteSearch(NoteQueryPayload(term: term, categorySlug: Book.previewType))
            let (previews, notes) = try await (previewsTask, notesTask)

            let previewIDs = Set(previews.compactMap(\.id))
            var seen = previewIDs
            let noteMatches = notes.compactMap { note -> Preview? in
                guard let id = note.attachment.id, !seen.contains(id) else { return nil }
                seen.insert(id)
                return note.attachment
            }

            return BookSearchResult(previews: previews, noteMatches: noteMatches)
        }
    }
}

extension CommandFactory<String?, BookSearchResult> {

    static var searchBooks: Self {
        CommandFactory { request in
            .searchBooks(
                database: request.commandDB,
                permission: request.permissions.previews.query,
                noteSearch: request.commands.notes.search
            )
            .logged(name: "Search Books", logger: request.logger)
        }
    }
}
