import Vapor
import WebAuth
import Fluent
import WebCore
import TmbrCore
import Foundation

struct PostsAPIController: RouteCollection {
    
    func boot(routes: RoutesBuilder) throws {
        // Group all API routes under /api/posts
        let postsRoute = routes.grouped("api", "posts")
        let protectedRoutes = postsRoute

        // GET /api/posts — cursor-paginated list with optional ?term= text and ?types= filter.
        // Supports ?since=&cursor=&limit= for pagination and ?term= for full-text search.
        // ?types=poem&types=essay keeps only posts of those types.
        // All can be combined; language filtering uses the request's Accept-Language preference.
        postsRoute.get { req async throws -> PageResult<PostResponse> in
            let baseURL = req.baseURL
            let pageQuery = try req.query.decode(PageQuery.self)
            let query = try req.query.decode(PostQueryPayload.self)
            let page = PageInput(since: pageQuery.since, before: pageQuery.cursorDate, limit: pageQuery.limit)
            let posts = try await req.commands.posts.list(
                ListPostsInput(term: query.term, types: query.selectedTypes, page: page)
            )
            return try PageResult(from: posts, limit: page.limit) { try PostResponse(post: $0, baseURL: baseURL) }
        }
        
        // GET /api/posts/:postID
        postsRoute.get(":postID") { req async throws -> PostResponse in
            guard let postID = req.parameters.get("postID", as: Int.self) else {
                throw Abort(.badRequest, reason: "Invalid post ID")
            }
            let post = try await req.commands.posts.fetch(postID, for: .read)
            return try await response(for: post, on: req)
        }
        
        // POST /api/posts
        protectedRoutes.post { req async throws -> PostResponse in
            let payload = try req.content.decode(PostPayload.self)
            let post = try await req.commands.posts.create(PostInput(payload: payload))
            return try await response(for: post, on: req)
        }
        
        // PUT /api/posts/:postID
        protectedRoutes.put(":postID") { req async throws -> PostResponse in
            guard let postID = req.parameters.get("postID", as: Int.self) else {
                throw Abort(.badRequest, reason: "Invalid post ID")
            }
            let payload = try req.content.decode(PostPayload.self)
            let input = PostInput(payload: payload)
            let post = try await req.commands.posts.edit(input.edit(id: postID))
            return try await response(for: post, on: req)
        }
        
        // DELETE /api/posts/:postID
        protectedRoutes.delete(":postID") { req async throws -> HTTPStatus in
            guard let postID = req.parameters.get("postID", as: Int.self) else {
                throw Abort(.badRequest, reason: "Invalid post ID")
            }
            try await req.commands.posts.delete(postID)
            return .noContent
        }
    }

    /// Loads what `PostResponse` embeds: the commands return the post without all its relations.
    private func response(for post: Post, on request: Request) async throws -> PostResponse {
        try await post.$author.load(on: request.commandDB)
        try await post.$attachment.load(on: request.commandDB)
        try await post.$quotes.load(on: request.commandDB)
        if let attachment = post.attachment {
            try await attachment.$image.load(on: request.commandDB)
            try await attachment.$catalogueCategory.load(on: request.commandDB)
        }
        return try PostResponse(post: post, baseURL: request.baseURL)
    }
}
