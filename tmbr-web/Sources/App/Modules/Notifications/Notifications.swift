import Fluent
import Vapor
import WebPush
import WebCore
import WebAuth

struct Notifications: Module {
    
    fileprivate struct ServiceKey: StorageKey {
        typealias Value = NotificationService
    }
    
    private let commands: Commands.Notifications
    
    private let permissions: PermissionScopes.Notifications
    
    init(
        commands: Commands.Notifications,
        permissions: PermissionScopes.Notifications
    ) {
        self.commands = commands
        self.permissions = permissions
    }
    
    func configure(_ app: Vapor.Application) async throws {
        app.migrations.add(AddWebPushSubscriptionLanguages())
        app.migrations.add(AddWebPushSubscriptionContentTypes())
        app.migrations.add(AddUniqueWebPushSubscriptionEndpoint())
        // Tests run without web push keys; everywhere else a missing VAPID_CONFIG is a startup error.
        if app.environment != .testing || Environment.webPush.vapidConfig != nil {
            await app.storage.setWithAsyncShutdown(
                ServiceKey.self,
                to: try NotificationService(app: app)
            )
        }
        try await app.permissions.add(scope: permissions)
        try await app.commands.add(collection: commands)
    }
    
    func boot(_ routes: RoutesBuilder) async throws {
        try routes.register(collection: NotificationsAPIController())
        try routes.register(collection: NotificationsWebController())
        routes
            .grouped(RecoverMiddleware())
            .get("notifications", page: Page(template: .notifications))
    }
}

extension Application {
    var notificationService: NotificationService? {
        storage[Notifications.ServiceKey.self]
    }
}

extension Module where Self == Notifications {
    static var notifications: Self {
        Notifications(
            commands: Commands.Notifications(),
            permissions: PermissionScopes.Notifications()
        )
    }
}
