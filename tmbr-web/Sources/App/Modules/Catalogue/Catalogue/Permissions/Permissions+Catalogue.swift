import WebAuth

extension PermissionScopes {
    var catalogue: PermissionScopes.Catalogue.Type { PermissionScopes.Catalogue.self }
}

extension PermissionScopes {
    struct Catalogue: PermissionScope, Sendable {
        
        let metadata: AuthPermission<Void>
        
        init(
            metadata: AuthPermission<Void> = .create("Only authors can look up addresses.")
        ) {
            self.metadata = metadata
        }
    }
}
