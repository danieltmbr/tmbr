import Foundation
import Vapor
import WebAuth
import WebCore
import TmbrCore

struct PendingCommentsViewModel: Encodable {

    struct Item: Encodable {

        let author: String

        let body: String

        let date: String

        /// For the moderator only; other people never see it. `nil` when Apple gave none.
        let fullName: String?

        let moderateAction: String

        let targetPath: String
    }

    private let csrf: String

    private let items: [Item]

    init(comments: [Comment], csrf: String) throws {
        self.csrf = csrf
        self.items = try comments.map { comment in
            let target = try comment.requireTarget()
            return Item(
                author: comment.author.publicName ?? "Anonymous",
                body: comment.body,
                date: comment.createdAt.formatted(.publishDate),
                fullName: comment.author.fullName,
                moderateAction: "/comments/\(try comment.requireID().uuidString)/moderate",
                targetPath: target.webPath
            )
        }
    }
}

extension Template where Model == PendingCommentsViewModel {
    static let pendingComments = Template(name: "Comments/pending")
}

extension Page {
    static var pendingComments: Self {
        Page(template: .pendingComments) { req in
            let comments = try await req.commands.comments.pending()
            let csrf = req.session.data[CommentSectionViewModel.csrfKey] ?? UUID().uuidString
            req.session.data[CommentSectionViewModel.csrfKey] = csrf
            return try PendingCommentsViewModel(comments: comments, csrf: csrf)
        }
    }
}
