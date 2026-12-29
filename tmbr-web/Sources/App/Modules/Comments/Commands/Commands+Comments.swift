import Foundation
import WebCore
import TmbrCore

extension Commands {
    var comments: Commands.Comments.Type { Commands.Comments.self }
}

extension Commands {
    struct Comments: CommandCollection, Sendable {

        /// Checks the viewer may read/comment on a target; returns the target's owner.
        let access: CommandFactory<FetchParameters<CommentTarget>, UserID>

        /// Whether the signed-in user's next comment on a target waits for approval.
        let approval: CommandFactory<CommentTarget, Bool>

        let create: CommandFactory<CreateCommentInput, Comment>

        let delete: CommandFactory<CommentID, CommentTarget>

        let edit: CommandFactory<EditCommentInput, Comment>

        let moderate: CommandFactory<ModerateCommentInput, Comment>

        /// The moderation queue: `query` filtered to pending comments, for admins.
        let pending: CommandFactory<Void, [Comment]>

        /// Comments matching the filters that the viewer may see.
        let query: CommandFactory<QueryCommentsInput, [Comment]>

        init(
            access: CommandFactory<FetchParameters<CommentTarget>, UserID> = .accessCommentTarget,
            approval: CommandFactory<CommentTarget, Bool> = .commentApproval,
            create: CommandFactory<CreateCommentInput, Comment> = .createComment,
            delete: CommandFactory<CommentID, CommentTarget> = .deleteComment,
            edit: CommandFactory<EditCommentInput, Comment> = .editComment,
            moderate: CommandFactory<ModerateCommentInput, Comment> = .moderateComment,
            pending: CommandFactory<Void, [Comment]> = .pendingComments,
            query: CommandFactory<QueryCommentsInput, [Comment]> = .queryComments
        ) {
            self.access = access
            self.approval = approval
            self.create = create
            self.delete = delete
            self.edit = edit
            self.moderate = moderate
            self.pending = pending
            self.query = query
        }
    }
}
