import WebAuth

extension PermissionScopes {
    var auth: PermissionScopes.Auth.Type { PermissionScopes.Auth.self }
}

extension PermissionScopes {
    struct Auth: PermissionScope, Sendable {

        let deleteAccount: AuthPermission<Void>

        let displayName: AuthPermission<Void>

        let profile: AuthPermission<Void>

        init(
            deleteAccount: AuthPermission<Void> = .deleteAccount,
            displayName: AuthPermission<Void> = .setDisplayName,
            profile: AuthPermission<Void> = .profile
        ) {
            self.deleteAccount = deleteAccount
            self.displayName = displayName
            self.profile = profile
        }
    }
}
