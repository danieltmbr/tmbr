import Foundation
import WebCore
import Fluent

struct MusicSearchInput: Sendable {

    let languages: Set<String>?

    let term: String?

    /// Slugs of the music types to search. `nil` searches all of them.
    let types: Set<String>?

    init(term: String?, types: Set<String>?, languages: Set<String>?) {
        self.languages = languages
        self.term = term
        self.types = types
    }
}

struct MusicSearchResult: Sendable {
    let previews: [Preview]
    let noteMatches: [Preview]
}

extension Command where Self == PlainCommand<MusicSearchInput, MusicSearchResult> {

    static func searchMusic(
        database: Database,
        noteSearch: CommandResolver<SearchNotesInput, [Note]>,
        previewSearch: CommandResolver<PreviewQueryInput, [Preview]>
    ) -> Self {
        PlainCommand { input in
            let allMusicSlugs: Set<String> = [Album.previewType, Playlist.previewType, Song.previewType]
            let requestedSlugs = input.types.map { allMusicSlugs.intersection($0) } ?? allMusicSlugs

            let categoryIDs = Set(
                try await CatalogueCategory.query(on: database)
                    .filter(\.$slug ~~ requestedSlugs)
                    .all()
                    .compactMap(\.id)
            )

            let previewInput = PreviewQueryInput(term: input.term, categoryIDs: categoryIDs)
            let noteInput = SearchNotesInput(term: input.term, categoryIDs: categoryIDs, languages: input.languages)

            async let previewsTask = previewSearch(previewInput)
            async let notesTask = noteSearch(noteInput)
            let (previews, notes) = try await (previewsTask, notesTask)

            let previewIDs = Set(previews.compactMap(\.id))
            var seen = previewIDs
            let noteMatches = notes.compactMap { note -> Preview? in
                guard let id = note.attachment.id, !seen.contains(id) else { return nil }
                seen.insert(id)
                return note.attachment
            }

            return MusicSearchResult(previews: previews, noteMatches: noteMatches)
        }
    }
}

extension CommandFactory<MusicSearchInput, MusicSearchResult> {

    static var searchMusic: Self {
        CommandFactory { request in
            .searchMusic(
                database: request.commandDB,
                noteSearch: request.commands.notes.search,
                previewSearch: request.commands.previews.list
            )
        }
    }
}
