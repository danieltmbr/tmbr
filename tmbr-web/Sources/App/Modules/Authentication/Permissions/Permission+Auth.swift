import Foundation
import WebCore
import WebAuth
import Vapor

extension AuthPermission<Void> {
    /// Readers can delete their account. Those who write for the site own its content.
    static var deleteAccount: AuthPermission<Void> {
        AuthPermission<Void>(
            "Accounts that write for this site can't be deleted here."
        ) { user, _ in
            user.role == .standard
        }
    }

    /// Any signed-in user has a profile, and only sees their own.
    static var profile: AuthPermission<Void> {
        AuthPermission<Void>()
    }

    /// Any signed-in user may change their own display name.
    static var setDisplayName: AuthPermission<Void> {
        AuthPermission<Void>()
    }
}
