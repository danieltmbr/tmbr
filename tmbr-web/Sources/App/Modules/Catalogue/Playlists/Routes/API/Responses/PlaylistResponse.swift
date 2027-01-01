import TmbrCore
import Vapor
import WebCore

extension PlaylistResponse {

    init(
        playlist: Playlist,
        notes: [Note],
        trackPreviews: [Preview] = [],
        platform: Platform<PlaylistMetadata> = .playlist
    ) throws {
        self.init(
            id: playlist.id!,
            access: playlist.access,
            artwork: playlist.artwork.map { ImageResponse(image: $0) },
            description: playlist.description,
            notes: notes.map { NoteResponse(note: $0) },
            owner: UserResponse(user: playlist.owner),
            preview: PreviewResponse(preview: playlist.preview),
            post: try playlist.post.map { try PostResponse(post: $0) },
            resources: playlist.resourceURLs.compactMap(platform.hyperlink),
            title: playlist.title,
            tracks: trackPreviews.enumerated().compactMap { index, preview in
                TrackItem(preview: preview, position: index + 1)
            }
        )
    }
}
