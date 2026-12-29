import Foundation
import WebCore
import WebAuth
import Vapor
import Fluent
import TmbrCore

/// A comment together with the owner of the page it is on (post author / catalogue item owner).
/// The owner is `nil` when the viewer can no longer access the target (e.g. a post moved back to draft).
typealias CommentOwnership = (comment: Comment, targetOwnerID: UserID?)

extension Permission<QueryBuilder<Comment>> {

    /// Everyone sees published comments; a signed-in user also sees their own pending ones,
    /// and admins see every pending one so they can moderate in place. Hidden comments never show.
    static var queryComments: Self {
        Permission<QueryBuilder<Comment>> { user, query in
            query.group(.or) { group in
                group.filter(\.$status == .published)
                if user?.role == .admin {
                    group.filter(\.$status == .pending)
                } else if let userID = user?.userID {
                    group.group(.and) { own in
                        own.filter(\.$status == .pending)
                        own.filter(\.$author.$id == userID)
                    }
                }
            }
        }
    }
}

extension AuthPermission<Void> {

    static var createComment: Self {
        AuthPermission<Void>(
            "Choose a display name before commenting."
        ) { user, _ in
            user.publicName != nil
        }
    }

    /// Any signed-in user; used to tell them whether their next comment needs approval.
    static var commenter: Self {
        AuthPermission<Void>()
    }

    static var reviewComments: Self {
        AuthPermission<Void>(
            "Only admins can review pending comments."
        ) { user, _ in
            user.role == .admin
        }
    }
}

extension AuthPermission<UserID> {

    /// Granted when the user's comments on a target owned by `targetOwnerID` skip approval:
    /// the target's owner and admins are always trusted.
    static var bypassCommentApproval: Self {
        AuthPermission<UserID>(
            "Comments from this user need approval."
        ) { user, targetOwnerID in
            user.role == .admin || user.userID == targetOwnerID
        }
    }
}

extension AuthPermission<Comment> {

    static var editComment: Self {
        AuthPermission<Comment>(
            "Only its author can edit a comment."
        ) { user, comment in
            comment.$author.id == user.userID && comment.status != .hidden
        }
    }

    static var moderateComment: Self {
        AuthPermission<Comment>(
            "Only admins can moderate comments."
        ) { user, _ in
            user.role == .admin
        }
    }
}

extension AuthPermission<CommentOwnership> {

    static var deleteComment: Self {
        AuthPermission<CommentOwnership>(
            "Only its author, the page's owner or an admin can delete a comment."
        ) { user, ownership in
            ownership.comment.$author.id == user.userID
                || ownership.targetOwnerID == user.userID
                || user.role == .admin
        }
    }
}
