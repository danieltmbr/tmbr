import Foundation
import WebCore

extension Commands {
    var music: Commands.Music.Type { Commands.Music.self }
}

extension Commands {

    struct Music: CommandCollection, Sendable {

        let search: CommandFactory<MusicSearchInput, MusicSearchResult>

        init(
            search: CommandFactory<MusicSearchInput, MusicSearchResult> = .searchMusic
        ) {
            self.search = search
        }
    }
}
