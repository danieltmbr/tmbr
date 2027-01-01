import Foundation
import TmbrCore
import WebAuth
import WebCore

extension BookResponse {

    init(
        book: Book,
        notes: [Note],
        platform: Platform<BookMetadata> = .book
    ) throws {
        self.init(
            id: book.id!,
            access: book.access,
            author: book.author,
            cover: book.cover.map { ImageResponse(image: $0) },
            genre: book.genre,
            notes: notes.map { NoteResponse(note: $0) },
            owner: UserResponse(user: book.owner),
            preview: PreviewResponse(preview: book.preview),
            post: try book.post.map { try PostResponse(post: $0) },
            releaseDate: book.releaseDate,
            resources: book.resourceURLs.compactMap(platform.hyperlink),
            title: book.title
        )
    }
}
