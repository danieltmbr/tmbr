import WebAuth
import Fluent
import TmbrCore

extension PermissionScopes {
    var comments: PermissionScopes.Comments.Type { PermissionScopes.Comments.self }
}

extension PermissionScopes {
    struct Comments: PermissionScope, Sendable {

        let bypassApproval: AuthPermission<UserID>

        let commenter: AuthPermission<Void>

        let create: AuthPermission<Void>

        let delete: AuthPermission<CommentOwnership>

        let edit: AuthPermission<Comment>

        let moderate: AuthPermission<Comment>

        let query: Permission<QueryBuilder<Comment>>

        let review: AuthPermission<Void>

        init(
            bypassApproval: AuthPermission<UserID> = .bypassCommentApproval,
            commenter: AuthPermission<Void> = .commenter,
            create: AuthPermission<Void> = .createComment,
            delete: AuthPermission<CommentOwnership> = .deleteComment,
            edit: AuthPermission<Comment> = .editComment,
            moderate: AuthPermission<Comment> = .moderateComment,
            query: Permission<QueryBuilder<Comment>> = .queryComments,
            review: AuthPermission<Void> = .reviewComments
        ) {
            self.bypassApproval = bypassApproval
            self.commenter = commenter
            self.create = create
            self.delete = delete
            self.edit = edit
            self.moderate = moderate
            self.query = query
            self.review = review
        }
    }
}
