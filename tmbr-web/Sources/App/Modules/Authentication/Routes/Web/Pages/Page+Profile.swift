import Foundation
import Vapor
import WebAuth
import WebCore

struct ProfileViewModel: Encodable {

    /// Whether the account can be deleted from this page.
    private let canDelete: Bool

    private let csrf: String

    /// The name in the field: the saved one, or the rejected one after a failed attempt.
    private let displayName: String

    private let error: String?

    private let fullName: String?

    /// Save only appears when the field differs from this.
    private let savedDisplayName: String

    init(
        user: User,
        canDelete: Bool,
        csrf: String,
        draft: String? = nil,
        error: String? = nil
    ) {
        let savedDisplayName = user.displayName ?? ""
        self.canDelete = canDelete
        self.csrf = csrf
        self.displayName = draft ?? savedDisplayName
        self.error = error
        self.fullName = user.fullName
        self.savedDisplayName = savedDisplayName
    }
}

extension ProfileViewModel {

    /// Session key of the CSRF token every form on the profile page carries.
    static let csrfKey = "csrf.profile"

    /// Session key of a rejected display name, so it can be put back into the field.
    static let draftKey = "profile.draft"

    /// Session key of a one-off error shown under the display name.
    static let errorKey = "profile.error"
}

extension Template where Model == ProfileViewModel {
    static let profile = Template(name: "Authentication/profile")
}

extension Page {

    /// Signed out, the missing permission leads to the sign-in page and back here.
    static var profile: Self {
        Page(template: .profile) { request in
            let user = try await request.permissions.auth.profile().user
            let canDelete = (try? await request.permissions.auth.deleteAccount.grant()) != nil
            let session = request.session
            let csrf = session.data[ProfileViewModel.csrfKey] ?? UUID().uuidString
            let draft = session.data[ProfileViewModel.draftKey]
            let error = session.data[ProfileViewModel.errorKey]
            session.data[ProfileViewModel.csrfKey] = csrf
            session.data[ProfileViewModel.draftKey] = nil
            session.data[ProfileViewModel.errorKey] = nil
            return ProfileViewModel(
                user: user,
                canDelete: canDelete,
                csrf: csrf,
                draft: draft,
                error: error
            )
        }
        .noStore()
    }
}
