import Foundation
import TmbrCore
import WebAuth
import WebCore

extension AlbumResponse {

    init(
        album: Album,
        notes: [Note],
        trackPreviews: [Preview] = [],
        platform: Platform<AlbumMetadata> = .album
    ) throws {
        self.init(
            id: album.id!,
            access: album.access,
            artist: album.artist,
            artwork: album.artwork.map { ImageResponse(image: $0) },
            genre: album.genre,
            notes: notes.map { NoteResponse(note: $0) },
            owner: UserResponse(user: album.owner),
            preview: PreviewResponse(preview: album.preview),
            post: try album.post.map { try PostResponse(post: $0) },
            releaseDate: album.releaseDate,
            resources: album.resourceURLs.compactMap(platform.hyperlink),
            title: album.title,
            tracks: trackPreviews.enumerated().compactMap { index, preview in
                TrackItem(preview: preview, position: index + 1)
            }
        )
    }
}
