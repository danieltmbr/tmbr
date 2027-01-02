import Foundation
import Vapor
import WebAuth
import WebCore
import TmbrCore

/// The comments section included by a page that has comments (`Comments/section.leaf`).
///
/// A page view model exposes it under the `comments` key, which the partial reads.
struct CommentSectionViewModel: Encodable {

    struct Item: Encodable {

        let anchor: String

        let author: String

        let body: String

        let canDelete: Bool

        let date: String

        let deleteAction: String

        let editAction: String

        /// True for the site's authors, whose name is followed by "author".
        let isAuthor: Bool

        let isEdited: Bool

        let isOwn: Bool

        let isPending: Bool

        /// True for admins on a pending comment: approve or hide it in place.
        let canModerate: Bool

        let moderateAction: String
    }

    struct Viewer: Encodable {

        /// True when the user replaced their display name, which is why a comment may need approval again.
        let hasChangedName: Bool

        /// True until the user has a display name; the section asks for one instead of showing the form.
        let needsDisplayName: Bool

        /// True when the user's next comment waits for approval: their first one, or the first with a new name.
        let needsApproval: Bool

        let suggestedName: String
    }

    private let action: String

    private let count: Int

    private let csrf: String?

    private let displayNameAction: String

    private let draft: String?

    private let error: String?

    /// False when the target doesn't take new comments (e.g. a draft post).
    private let isOpen: Bool

    private let items: [Item]

    private let maximumLength: Int

    private let returnPath: String

    private let signInURL: String

    private let viewer: Viewer?

    init(target: CommentTarget, request: Request) async throws {
        let page = target.webPath
        let comments = try await request.commands.comments.query(
            QueryCommentsInput(target: target, page: PageInput(limit: 500))
        )
        let ownerID = try? await request.commands.comments.access(target, for: .read)
        let isOpen = (try? await request.commands.comments.access(target, for: .write)) != nil

        var items: [Item] = []
        for comment in comments.prefix(500).reversed() {
            let id = try comment.requireID().uuidString
            let canDelete = (try? await request.permissions.comments.delete.grant((comment, ownerID))) != nil
            let isOwn = (try? await request.permissions.comments.edit.grant(comment)) != nil
            let isPending = comment.status == .pending
            var canModerate = false
            if isPending {
                canModerate = (try? await request.permissions.comments.moderate.grant(comment)) != nil
            }
            items.append(Item(
                anchor: "comment-\(id)",
                author: comment.authorName,
                body: comment.body,
                canDelete: canDelete,
                date: comment.createdAt.formatted(.publishDate),
                deleteAction: "/comments/\(id)/delete",
                editAction: "/comments/\(id)/edit",
                isAuthor: comment.author?.isSiteAuthor ?? false,
                isEdited: comment.editedAt != nil,
                isOwn: isOwn,
                isPending: isPending,
                canModerate: canModerate,
                moderateAction: "/comments/\(id)/moderate"
            ))
        }

        var viewer: Viewer?
        if isOpen, let user = try? await request.permissions.comments.commenter.grant() {
            let needsApproval = (try? await request.commands.comments.approval(target)) ?? true
            viewer = Viewer(
                hasChangedName: user.displayNameChangedAt != nil,
                needsDisplayName: user.publicName == nil,
                needsApproval: needsApproval,
                suggestedName: user.fullName ?? ""
            )
        }

        // Only signed-in people get forms. A session for anyone else would add a database row per visitor.
        var csrf: String?
        var draft: String?
        var error: String?
        if request.auth.has(User.self) {
            let session = request.session
            csrf = session.data[Self.csrfKey] ?? UUID().uuidString
            draft = session.data[Self.draftKey]
            error = session.data[Self.errorKey]
            session.data[Self.csrfKey] = csrf
            session.data[Self.draftKey] = nil
            session.data[Self.errorKey] = nil
        }

        let returnPath = "\(page)#comments"
        var signIn = URLComponents()
        signIn.path = "/signin"
        signIn.queryItems = [.redirectReturn(path: returnPath)]

        self.action = target.commentsWebPath
        self.count = items.count
        self.csrf = csrf
        self.displayNameAction = "/comments/display-name"
        self.draft = draft
        self.error = error
        self.isOpen = isOpen
        self.items = items
        self.maximumLength = Validator<String>.commentBodyMaximumLength
        self.returnPath = returnPath
        self.signInURL = signIn.string ?? "/signin"
        self.viewer = viewer
    }
}

extension CommentSectionViewModel {

    /// Session key of the CSRF token every comments form carries.
    static let csrfKey = "csrf.comments"

    /// Session key of a one-off error shown above the comment form after a failed submission.
    static let errorKey = "comments.error"

    /// Session key of the body of a failed submission, so it can be put back into the form.
    static let draftKey = "comments.draft"
}
