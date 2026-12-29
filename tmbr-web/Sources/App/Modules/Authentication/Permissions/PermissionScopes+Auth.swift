import WebAuth

extension PermissionScopes {
    var auth: PermissionScopes.Auth.Type { PermissionScopes.Auth.self }
}

extension PermissionScopes {
    struct Auth: PermissionScope, Sendable {

        let displayName: AuthPermission<Void>

        let signOut: AuthPermission<Void>

        init(
            displayName: AuthPermission<Void> = .setDisplayName,
            signOut: AuthPermission<Void> = .signOut
        ) {
            self.displayName = displayName
            self.signOut = signOut
        }
    }
}
