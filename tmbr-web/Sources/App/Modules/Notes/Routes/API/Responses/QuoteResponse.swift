import Foundation
import Vapor
import TmbrCore

extension QuoteResponse {

    init(quote: Quote) throws {
        guard let id = quote.id else {
            throw Abort(.internalServerError, reason: "Quote missing id")
        }
        self.init(
            id: id,
            body: quote.body,
            createdAt: quote.createdAt ?? .now,
            source: try QuoteSource(quote: quote)
        )
    }

    /// Convenience for building a post-sourced response when the `Post` is already in scope,
    /// avoiding a redundant eager-load of `quote.$post`.
    init(quote: Quote, post: Post) throws {
        guard let id = quote.id else {
            throw Abort(.internalServerError, reason: "Quote missing id")
        }
        self.init(
            id: id,
            body: quote.body,
            createdAt: quote.createdAt ?? .now,
            source: QuoteSource(post: post, postID: try post.requireID())
        )
    }
}

extension QuoteSource {

    init(quote: Quote) throws {
        if let note = quote.note, let noteID = quote.$note.id {
            self.init(note: note, noteID: noteID)
        } else if let post = quote.post, let postID = quote.$post.id {
            self.init(post: post, postID: postID)
        } else {
            throw Abort(.internalServerError, reason: "Quote has neither note nor post source")
        }
    }

    init(note: Note, noteID: NoteID) {
        let attachment = note.attachment
        self.init(
            kind: .note,
            title: attachment.primaryInfo,
            subtitle: attachment.secondaryInfo,
            type: attachment.catalogueCategory?.slug,
            preview: PreviewResponse(preview: attachment),
            noteID: noteID,
            postID: nil
        )
    }

    init(post: Post, postID: PostID) {
        self.init(
            kind: .post,
            title: post.title,
            subtitle: nil,
            type: nil,
            preview: post.attachment.map { PreviewResponse(preview: $0) },
            noteID: nil,
            postID: postID
        )
    }
}
