import Vapor
import Foundation
import WebAuth
import WebCore
import TmbrCore

struct PlaylistViewModel: Encodable, Sendable {

    private let id: PlaylistID

    private let artwork: ImageViewModel?

    private let allowsNewNote: Bool

    private let platformCreatedAt: String?

    private let description: String?

    private let metadataEndpoint: String?

    /// `nil` in the editor's preview, where the item doesn't exist yet.
    private var comments: CommentSectionViewModel?

    /// Set only for public items.
    private var meta: HeadMetadata?

    private let notes: [NoteViewModel]

    private let notesEndpoint: String

    private let post: PostItemViewModel?

    private let resources: [Hyperlink]

    private let syncEndpoint: String?

    private let title: String

    let _csrf: String?

    private let tracks: [TrackViewModel]

    init(
        id: PlaylistID,
        artwork: ImageViewModel?,
        allowsNewNote: Bool,
        platformCreatedAt: String?,
        description: String?,
        metadataEndpoint: String?,
        notes: [NoteViewModel],
        notesEndpoint: String,
        post: PostItemViewModel?,
        resources: [Hyperlink],
        syncEndpoint: String?,
        title: String,
        tracks: [TrackViewModel] = [],
        csrf: String? = nil
    ) {
        self.id = id
        self.artwork = artwork
        self.allowsNewNote = allowsNewNote
        self.platformCreatedAt = platformCreatedAt
        self.description = description
        self.metadataEndpoint = metadataEndpoint
        self.notes = notes
        self.notesEndpoint = notesEndpoint
        self.post = post
        self.resources = resources
        self.syncEndpoint = syncEndpoint
        self.title = title
        self.tracks = tracks
        self._csrf = csrf
    }

    init(
        playlist: Playlist,
        notes: [Note],
        markdownFormatter formatter: MarkdownFormatter,
        tracks: [TrackViewModel],
        allowsNewNote: Bool,
        comments: CommentSectionViewModel,
        csrf: String? = nil,
        platform: Platform<PlaylistMetadata> = .playlist
    ) throws {
        let playlistID = try playlist.requireID()
        let resources = playlist.resourceURLs.compactMap(platform.hyperlink)
        let platformURL: URL? = allowsNewNote
            ? playlist.resourceURLs.compactMap { URL(string: $0) }.first(where: { platform.name(for: $0) != nil })
            : nil
        let syncEndpoint: String? = platformURL != nil ? "/playlists/\(playlistID)/sync-tracks" : nil
        let metadataEndpoint: String? = platformURL.map { url in
            let encoded = url.absoluteString.addingPercentEncoding(withAllowedCharacters: CharacterSet.urlQueryAllowed) ?? url.absoluteString
            return "/playlists/metadata?url=\(encoded)"
        }
        self.init(
            id: playlistID,
            artwork: playlist.artwork.flatMap {
                ImageViewModel(image: $0)
            },
            allowsNewNote: allowsNewNote,
            platformCreatedAt: playlist.platformCreatedAt.map { $0.formatted(.releaseDate) },
            description: playlist.description,
            metadataEndpoint: metadataEndpoint,
            notes: try notes.map { try NoteViewModel(note: $0, markdownFormatter: formatter, isEditable: allowsNewNote) },
            notesEndpoint: "/playlists/\(playlistID)/notes",
            post: try playlist.post.map(PostItemViewModel.init),
            resources: resources,
            syncEndpoint: syncEndpoint,
            title: playlist.title,
            tracks: tracks,
            csrf: csrf
        )
        self.comments = comments
        meta = try HeadMetadata(item: playlist, title: playlist.title, subtitle: nil, route: "playlists")
    }
}

extension Template where Model == PlaylistViewModel {
    static let playlist = Template(name: "Catalogue/Playlists/playlist")
}

extension Page {
    static var playlist: Self {
        Page(template: .playlist) { request in
            guard let playlistID = request.parameters.get("playlistID", as: Int.self) else {
                throw Abort(.badRequest)
            }
            async let playlist = request.commands.playlists.fetch(playlistID, for: .read)
            async let playlistNotes = request.commands.notes.query(id: playlistID, of: Playlist.previewType, languages: request.languagePreference)
            async let trackPreviews = request.commands.previews.listContainerPreviews("playlist", playlistID)
            let resolvedPlaylist = try await playlist
            let allowsNewNote = (try? await request.permissions.playlists.edit.grant(resolvedPlaylist)) != nil
            let resolvedTrackPreviews = try await trackPreviews
            let tracks = resolvedTrackPreviews.enumerated().compactMap { index, preview -> TrackViewModel? in
                TrackViewModel(preview: preview, position: index + 1)
            }
            let csrf: String?
            if allowsNewNote {
                let token = UUID().uuidString
                request.session.data["csrf.sync"] = token
                csrf = token
            } else {
                csrf = nil
            }
            let comments = try await CommentSectionViewModel(target: .catalogueItem(resolvedPlaylist.$preview.id), request: request)
            let notes = try await playlistNotes
            return try PlaylistViewModel(
                playlist: resolvedPlaylist,
                notes: notes,
                markdownFormatter: try await request.markdownFormatter(for: notes.map(\.body)),
                tracks: tracks,
                allowsNewNote: allowsNewNote,
                comments: comments,
                csrf: csrf
            )
        }
    }
}
