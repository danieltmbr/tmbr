import Foundation
import Vapor
import WebCore
import Logging
import Fluent
import WebAuth

struct AddImageInput: Sendable {

    let alt: String?

    let data: Data

    init(alt: String?, data: Data) {
        self.alt = alt
        self.data = data
    }

    init(payload: ImageUploadPayload) {
        self.init(alt: payload.alt, data: Data(buffer: payload.image.data))
    }
}

struct AddImageCommand: Command {
    
    typealias Input = AddImageInput
    
    typealias Output = Image

    private let database: Database
    
    private let logger: Logger
        
    private let permission: AuthPermissionResolver<Void>
    
    private let storage: ImageService

    init(
        database: Database,
        logger: Logger,
        permission: AuthPermissionResolver<Void>,
        storage: ImageService
    ) {
        self.database = database
        self.logger = logger
        self.permission = permission
        self.storage = storage
    }

    func execute(_ input: AddImageInput) async throws -> Image {
        let user = try await permission.grant()
        let meta = try await storage.store(input.data)
        let image = Image(
            alt: input.alt,
            key: meta.key,
            thumbnailKey: meta.thumbnailKey,
            size: meta.size,
            ownerID: user.id!
        )
        do {
            try await image.save(on: database)
        } catch {
            try await storage.delete(meta.key)
            try await storage.delete(meta.thumbnailKey)
            throw error
        }
        return image
    }
}

extension CommandFactory<AddImageInput, Image> {

    static var addImage: Self {
        CommandFactory { request in
            AddImageCommand(
                database: request.commandDB,
                logger: request.application.logger,
                permission: request.permissions.gallery.create,
                storage: request.application.imageService!
            )
            .logged(logger: request.logger)
        }
    }
}
