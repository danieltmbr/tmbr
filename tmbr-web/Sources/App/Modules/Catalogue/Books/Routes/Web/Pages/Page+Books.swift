import Vapor
import WebCore
import Foundation

extension Template where Model == CatalogueListViewModel {
    static let books = Template(name: "Catalogue/list")
}

extension Page {
    static var books: Self {
        Page(template: .books) { req in
            let term = try? req.query.get(String.self, at: "term")
            async let result = req.commands.books.search(term)
            let compose = ComposePopupViewModel(req.permissions.compose(.book))
            let baseURL = req.baseURL
            let resolved = try await result
            return try CatalogueListViewModel(
                path: "/books",
                pageTitle: "Books",
                compose: compose,
                term: term,
                previews: resolved.previews.map { PreviewViewModel(preview: $0, baseURL: baseURL) }
                    + resolved.noteMatches.map { PreviewViewModel(preview: $0, baseURL: baseURL, isNoteMatch: true) }
            )
        }
    }
}
