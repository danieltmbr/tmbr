import Foundation
import WebCore
import WebAuth
import Vapor

extension AuthPermission<Void> {
    static var signOut: AuthPermission<Void> {
        AuthPermission<Void>()
    }

    /// Any signed-in user may change their own display name.
    static var setDisplayName: AuthPermission<Void> {
        AuthPermission<Void>()
    }
}
