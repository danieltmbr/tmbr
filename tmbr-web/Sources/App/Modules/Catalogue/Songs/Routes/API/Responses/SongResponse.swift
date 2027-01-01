import Foundation
import TmbrCore
import WebAuth
import WebCore

extension SongResponse {

    init(
        song: Song,
        notes: [Note],
        platform: Platform<SongMetadata> = .song
    ) throws {
        self.init(
            id: song.id!,
            access: song.access,
            album: song.album,
            artist: song.artist,
            artwork: song.artwork.map { ImageResponse(image: $0) },
            genre: song.genre,
            notes: notes.map { NoteResponse(note: $0) },
            owner: UserResponse(user: song.owner),
            preview: PreviewResponse(preview: song.preview),
            post: try song.post.map { try PostResponse(post: $0) },
            releaseDate: song.releaseDate,
            resources: song.resourceURLs.compactMap(platform.hyperlink),
            title: song.title
        )
    }
}
