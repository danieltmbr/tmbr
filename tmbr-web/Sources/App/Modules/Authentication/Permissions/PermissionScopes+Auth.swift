import WebAuth

extension PermissionScopes {
    var auth: PermissionScopes.Auth.Type { PermissionScopes.Auth.self }
}

extension PermissionScopes {
    struct Auth: PermissionScope, Sendable {

        let displayName: AuthPermission<Void>

        let profile: AuthPermission<Void>

        init(
            displayName: AuthPermission<Void> = .setDisplayName,
            profile: AuthPermission<Void> = .profile
        ) {
            self.displayName = displayName
            self.profile = profile
        }
    }
}
