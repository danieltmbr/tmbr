import Vapor
import Foundation
import WebAuth
import WebCore
import TmbrCore

struct CatalogueItemViewModel: Encodable, Sendable {

    private let title: String

    private let subtitle: String?

    private let artwork: ImageViewModel?

    private let info: String?

    /// `nil` for tracks, which can't have comments, and in the editor's preview.
    private var comments: CommentSectionViewModel?

    /// Set only for public items.
    private var meta: HeadMetadata?

    private let notes: [NoteViewModel]

    private let notesEndpoint: String

    private let resources: [Hyperlink]

    private let allowsNewNote: Bool

    private let post: PostItemViewModel?

    init(
        title: String,
        subtitle: String? = nil,
        artwork: ImageViewModel? = nil,
        info: String? = nil,
        notes: [NoteViewModel] = [],
        notesEndpoint: String = "",
        resources: [Hyperlink] = [],
        allowsNewNote: Bool = false,
        post: PostItemViewModel? = nil
    ) {
        self.title = title
        self.subtitle = subtitle
        self.artwork = artwork
        self.info = info
        self.notes = notes
        self.notesEndpoint = notesEndpoint
        self.resources = resources
        self.allowsNewNote = allowsNewNote
        self.post = post
    }

    init(
        preview: Preview,
        notes: [Note],
        markdownFormatter formatter: MarkdownFormatter,
        allowsNewNote: Bool,
        comments: CommentSectionViewModel?
    ) throws {
        self.init(
            title: preview.primaryInfo,
            subtitle: preview.secondaryInfo,
            artwork: preview.image.flatMap { ImageViewModel(image: $0) },
            notes: try notes.map { try NoteViewModel(note: $0, markdownFormatter: formatter, isEditable: allowsNewNote) },
            notesEndpoint: "/catalogue/item/\(preview.id!)/notes",
            resources: preview.externalLinks.compactMap { urlString in
                guard let url = URL(string: urlString) else { return nil }
                return Hyperlink(label: url.host ?? urlString, url: url)
            },
            allowsNewNote: allowsNewNote
        )
        self.comments = comments
        meta = try HeadMetadata(preview: preview)
    }
}

extension Template where Model == CatalogueItemViewModel {
    static let catalogueItem = Template(name: "Previews/preview")
    static let cataloguePreview = Template(name: "Previews/preview")
}

private struct CataloguePreviewPayload: Content {
    let title: String
    let subtitle: String?
    let artworkURL: String?
    let url: String?
    let notes: String
}

extension Page {
    static var cataloguePreview: Self {
        Page(template: .cataloguePreview) { request in
            try await request.permissions.previews.create.grant()
            let payload = try request.content.decode(CataloguePreviewPayload.self)
            let formatter = try await request.markdownFormatter(for: [payload.notes])
            let notes: [NoteViewModel] = payload.notes.isEmpty ? [] : [
                NoteViewModel(
                    id: UUID(),
                    body: formatter.format(payload.notes),
                    created: Date.now.formatted(.publishDate)
                )
            ]
            let resource: Hyperlink? = payload.url.flatMap { urlString in
                guard !urlString.isEmpty, let url = URL(string: urlString) else { return nil }
                return Hyperlink(label: url.host ?? urlString, url: url)
            }
            return CatalogueItemViewModel(
                title: "Preview: \(payload.title)",
                subtitle: payload.subtitle,
                artwork: payload.artworkURL.flatMap { url in
                    url.isEmpty ? nil : ImageViewModel(previewURL: url)
                },
                notes: notes,
                resources: resource.map { [$0] } ?? []
            )
        }
    }

    static var catalogueItem: Self {
        Page { request in
            guard let previewID = request.parameters.get("previewID", as: UUID.self) else {
                throw Abort(.badRequest)
            }
            async let preview = request.commands.previews.fetch(previewID, for: .read)
            async let notes = request.commands.notes.fetchByAttachment(previewID)
            let resolvedPreview = try await preview
            try await resolvedPreview.$catalogueCategory.load(on: request.commandDB)
            // Comments, quotes and notifications only know the preview, so their links lead here first.
            if let path = resolvedPreview.itemPath {
                return request.redirect(to: request.url.query.map { "\(path)?\($0)" } ?? path)
            }
            let allowsNewNote = (try? await request.permissions.previews.edit.grant(resolvedPreview)) != nil
            let comments = resolvedPreview.catalogueCategory?.kind.isShallow == true
                ? nil
                : try await CommentSectionViewModel(target: .catalogueItem(previewID), request: request)
            let resolvedNotes = try await notes
            let model = try CatalogueItemViewModel(
                preview: resolvedPreview,
                notes: resolvedNotes,
                markdownFormatter: try await request.markdownFormatter(for: resolvedNotes.map(\.body)),
                allowsNewNote: allowsNewNote,
                comments: comments
            )
            return try await Template.catalogueItem.render(model, with: request.view)
        }
    }
}
