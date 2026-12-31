import Foundation
import WebCore
import WebAuth
import Vapor

extension AuthPermission<Void> {
    /// Any signed-in user has a profile, and only sees their own.
    static var profile: AuthPermission<Void> {
        AuthPermission<Void>()
    }

    /// Any signed-in user may change their own display name.
    static var setDisplayName: AuthPermission<Void> {
        AuthPermission<Void>()
    }
}
