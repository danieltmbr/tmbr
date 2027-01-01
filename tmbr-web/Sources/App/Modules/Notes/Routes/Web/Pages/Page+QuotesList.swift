import Foundation
import WebCore
import TmbrCore
import Vapor

struct QuotesListViewModel: Encodable, Sendable {
    private let meta: HeadMetadata
    private let quotes: [QuoteItemViewModel]
    private let panels: [FilterPanelViewModel]
    private let term: String?
    private let isFiltered: Bool

    init(meta: HeadMetadata, quotes: [QuoteResponse], panels: [FilterPanelViewModel], term: String?, isFiltered: Bool) {
        self.meta = meta
        self.quotes = quotes.map(QuoteItemViewModel.init)
        self.panels = panels
        self.term = term
        self.isFiltered = isFiltered
    }
}

extension Template where Model == QuotesListViewModel {
    static let quotesList = Template(name: "Quotes/quotes")
}

extension Page {
    static var quotesList: Self {
        Page(template: .quotesList) { req in
            let payload = try req.query.decode(CatalogueQueryPayload.self)
            let allCategories = try await req.commands.catalogueCategories.list()
            let mapper = CatalogueQueryMapper(categories: allCategories)
            let input = ListQuotesInput(term: payload.term, categoryIDs: mapper.quoteCategoryIDs(from: payload), page: nil)
            let quotes: [Quote] = try await req.commands.quotes.list(input)
            let baseURL = req.baseURL
            let responses = try quotes.map { try QuoteResponse(quote: $0, baseURL: baseURL) }
            let typeItems = allCategories
                .filter { $0.parentSlug == nil }
                .map { cat in
                    FilterItemViewModel(
                        icon: cat.icon ?? "link",
                        label: cat.name,
                        value: cat.slug
                    ).check(payload.types?.contains(cat.slug) ?? true)
                }
            let isFiltered = payload.term != nil || payload.types != nil || payload.languages != nil
            return QuotesListViewModel(
                meta: try .section(
                    "Quotes",
                    description: "Quotes from the posts and notes of Daniel Tombor.",
                    path: "/quotes"
                ),
                quotes: responses,
                panels: [.types(typeItems)],
                term: payload.term,
                isFiltered: isFiltered
            )
        }
    }
}
