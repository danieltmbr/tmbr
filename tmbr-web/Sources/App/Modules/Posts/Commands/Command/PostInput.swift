import Foundation
import Vapor
import WebCore
import TmbrCore

struct PostInput: Sendable {

    let body: String

    let language: Language

    let state: Post.State

    /// `nil` leaves the stored summary unchanged, a blank value clears it.
    let summary: String?

    let title: String

    /// Required for a new post. `nil` leaves the stored type of an existing one unchanged.
    let type: PostType?

    init(
        body: String,
        language: Language,
        state: Post.State,
        summary: String?,
        title: String,
        type: PostType?
    ) {
        self.body = body
        self.language = language
        self.state = state
        self.summary = summary
        self.title = title
        self.type = type
    }

    init(payload: PostPayload) {
        self.init(
            body: payload.body ?? "",
            language: payload.language,
            state: payload.state,
            summary: payload.summary,
            title: payload.title,
            type: payload.type
        )
    }
}

typealias EditPostInput = EditInput<Post, PostInput>

extension PostInput {

    func edit(id: PostID) -> EditPostInput {
        EditPostInput(id: id, parameters: self)
    }
}

extension Validator where Input == PostInput {

    static var post: Self {
        Validator { post in
            guard !post.title.trimmed.isEmpty else {
                throw Abort(.badRequest, reason: "Title is required")
            }
            guard post.state != .published || !post.body.trimmed.isEmpty else {
                throw Abort(.badRequest, reason: "Sorry, can't publish an empty post.")
            }
        }
    }
}
