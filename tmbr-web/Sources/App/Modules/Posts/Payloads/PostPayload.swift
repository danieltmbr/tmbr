import Vapor
import Foundation
import TmbrCore

struct PostPayload: Decodable, Sendable {

    let title: String

    let body: String?

    let language: Language

    let state: Post.State

    /// Missing leaves the stored summary unchanged, an empty value clears it.
    let summary: String?

    /// Required for a new post. Missing leaves the stored type of an existing one unchanged.
    let type: PostType?

    let _csrf: String?

    /// Where the browser keeps the editor's draft, so it can be cleared once the post is saved.
    let draftKey: String?

    init(
        title: String = "",
        body: String? = nil,
        language: Language = .en,
        state: Post.State = .draft,
        summary: String? = nil,
        type: PostType? = nil,
        _csrf: String? = nil,
        draftKey: String? = nil
    ) {
        self.title = title
        self.body = body
        self.language = language
        self.state = state
        self.summary = summary
        self.type = type
        self._csrf = _csrf
        self.draftKey = draftKey
    }
}

extension PostPayload {
    // TODO: This could also follow functional patterns like Permissions and Commands
    func validate() throws {
        guard !title.trimmed.isEmpty else {
            throw Abort(.badRequest, reason: "Title is required")
        }
        guard state != .published || !body.trimmed.isEmpty else {
            throw Abort(.badRequest, reason: "Sorry, can't publish an empty post.")
        }
    }
}

extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var nonBlank: String? {
        trimmed.isEmpty ? nil : trimmed
    }
}

private extension Optional<String> {
    var trimmed: String {
        self?.trimmed ?? ""
    }
}
