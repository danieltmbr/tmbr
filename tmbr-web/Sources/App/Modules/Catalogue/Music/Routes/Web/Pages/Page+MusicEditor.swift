import Vapor
import WebCore
import WebAuth
import Foundation

struct MusicEditorViewModel: Encodable, Sendable {

    let _csrf: String?
    
    let error: String? = nil
    
    let id: Int? = nil
    
    let notes: [NoteEditorViewModel] = []
    
    let pageTitle: String
    
    let resourceURLs: [String] = []
    
    let submit: Form.Submit
}

extension Template where Model == MusicEditorViewModel {
    static let musicEditor = Template(name: "Catalogue/Music/music-editor")
}

extension Page {
    static var newMusic: Self {
        Page(template: .musicEditor) { req in
            let allowed: ComposeDefinition = req.permissions.compose(.music)
            guard !allowed.sections.isEmpty else {
                // "Unauthorized" leads to sign-in, which sends someone who is signed in straight back here.
                throw req.auth.has(User.self)
                    ? Abort(.forbidden, reason: "You don't have permission to add music.")
                    : Abort(.unauthorized)
            }
            let csrf = UUID().uuidString
            req.session.data["csrf.editor"] = csrf
            return MusicEditorViewModel(
                _csrf: csrf,
                pageTitle: "New music",
                submit: Form.Submit(action: "/songs/new", label: "Save")
            )
        }
        .noStore()
    }
}
