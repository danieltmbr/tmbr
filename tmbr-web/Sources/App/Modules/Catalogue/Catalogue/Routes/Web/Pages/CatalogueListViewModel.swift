import Vapor
import WebCore

struct CatalogueListViewModel: Encodable, Sendable {

    let meta: HeadMetadata

    let pageTitle: String

    let compose: ComposePopupViewModel?

    let panels: [FilterPanelViewModel]

    let term: String?

    let previews: [PreviewViewModel]

    init(
        path: String,
        pageTitle: String,
        compose: ComposePopupViewModel?,
        panels: [FilterPanelViewModel] = [],
        term: String?,
        previews: [PreviewViewModel]
    ) throws {
        self.meta = try .section(
            pageTitle,
            description: "\(pageTitle) in Daniel Tombor's catalogue, with personal notes.",
            path: path
        )
        self.pageTitle = pageTitle
        self.compose = compose
        self.panels = panels
        self.term = term
        self.previews = previews
    }
}
