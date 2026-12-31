import TmbrCore
import Vapor

extension CommentResponse: @retroactive Content {}
extension CommentResponse: @retroactive AsyncResponseEncodable {}

extension CommentResponse {

    /// Requires `comment.author` to be eager loaded.
    init(comment: Comment) throws {
        self.init(
            id: try comment.requireID(),
            author: try comment.author.map { author in
                Author(id: try author.requireID(), displayName: comment.authorName)
            },
            body: comment.body,
            created: comment.createdAt,
            edited: comment.editedAt,
            status: comment.status,
            target: try comment.requireTarget()
        )
    }
}
