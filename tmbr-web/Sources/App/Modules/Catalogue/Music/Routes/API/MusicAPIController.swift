import Vapor
import WebCore
import TmbrCore

struct MusicAPIController: RouteCollection {

    func boot(routes: RoutesBuilder) throws {
        let musicRoute = routes.grouped("api", "music")

        // GET /api/music?term=...
        musicRoute.get { request async throws -> [PreviewResponse] in
            let payload = try request.query.decode(CatalogueQueryPayload.self)
            let input = MusicSearchInput(term: payload.term, types: payload.types, languages: payload.languages)
            let result = try await request.commands.music.search(input)
            return result.previews.map { PreviewResponse(preview: $0) }
                + result.noteMatches.map { PreviewResponse(preview: $0, isNoteMatch: true) }
        }
    }
}
