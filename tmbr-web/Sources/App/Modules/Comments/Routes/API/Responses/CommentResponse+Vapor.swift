import TmbrCore
import Vapor

extension CommentResponse: @retroactive Content {}
extension CommentResponse: @retroactive AsyncResponseEncodable {}

extension CommentResponse {

    /// Requires `comment.author` to be eager loaded.
    init(comment: Comment, viewerID: UserID?) throws {
        let author = comment.author
        self.init(
            id: try comment.requireID(),
            author: Author(
                id: try author.requireID(),
                displayName: author.publicName ?? "Anonymous"
            ),
            body: comment.body,
            created: comment.createdAt,
            edited: comment.editedAt,
            isOwn: viewerID != nil && comment.$author.id == viewerID,
            status: comment.status,
            target: try comment.requireTarget()
        )
    }
}
