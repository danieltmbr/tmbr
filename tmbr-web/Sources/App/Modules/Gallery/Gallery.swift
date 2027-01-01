import Vapor
import Fluent
import WebCore
import SotoCore
import WebAuth

struct Gallery: Module {
    fileprivate struct ServiceKey: StorageKey {
        typealias Value = ImageService
    }
    
    private let commands: Commands.Gallery
    
    private let permissions: PermissionScopes.Gallery
    
    init(
        commands: Commands.Gallery,
        permissions: PermissionScopes.Gallery
    ) {
        self.commands = commands
        self.permissions = permissions
    }

    func configure(_ app: Vapor.Application) async throws {
        app.migrations.add(AddSourceURLToImage())
        app.migrations.add(AddPageKeyToImage())
        app.asyncCommands.use(PreparePhotosCommand(), as: "prepare-photos")
        // Tests run without AWS credentials; everywhere else missing S3 settings are a startup error.
        if app.environment != .testing || Environment.get("AWS_S3_BUCKET") != nil {
            let storage = S3FileStorage(
                bucket: Environment.gallery.bucket,
                region: Region(rawValue: Environment.gallery.region)
            )
            app.imageService = DefaultImageService(storage: storage)
        }
        try await app.permissions.add(scope: permissions)
        try await app.commands.add(collection: commands)
    }
    
    func boot(_ routes: RoutesBuilder) async throws {
        try routes.register(collection: GalleryAPIController())
        try routes
            .grouped(RecoverMiddleware())
            .register(collection: GalleryWebController())
    }
}

extension Module where Self == Gallery {
    static var gallery: Self {
        Gallery(
            commands: Commands.Gallery(),
            permissions: PermissionScopes.Gallery()
        )
    }
}

extension Application {
    var imageService: ImageService? {
        get { storage[Gallery.ServiceKey.self] }
        set { storage[Gallery.ServiceKey.self] = newValue }
    }
}
