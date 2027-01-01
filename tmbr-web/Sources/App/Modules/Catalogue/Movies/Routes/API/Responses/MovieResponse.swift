import Foundation
import TmbrCore
import WebAuth
import WebCore

extension MovieResponse {

    init(
        movie: Movie,
        notes: [Note],
        platform: Platform<MovieMetadata> = .movie
    ) throws {
        self.init(
            id: movie.id!,
            access: movie.access,
            cover: movie.cover.map { ImageResponse(image: $0) },
            director: movie.director,
            genre: movie.genre,
            notes: notes.map { NoteResponse(note: $0) },
            owner: UserResponse(user: movie.owner),
            preview: PreviewResponse(preview: movie.preview),
            post: try movie.post.map { try PostResponse(post: $0) },
            releaseDate: movie.releaseDate,
            resources: movie.resourceURLs.compactMap(platform.hyperlink),
            title: movie.title
        )
    }
}
