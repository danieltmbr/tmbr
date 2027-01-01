import Foundation
import Vapor
import WebCore
import Logging
import Fluent
import WebAuth

struct AddImageFromURLInput: Sendable {

    let alt: String?

    let url: String

    init(url: String, alt: String?) {
        self.alt = alt
        self.url = url
    }

    init(payload: ImageURLPayload) {
        self.init(url: payload.url, alt: payload.alt)
    }
}

/// Downloads an image from an external URL, stores the file
/// (plus thumbnail), and saves an `Image` record with `sourceURL` set for deduplication.
/// If the database save fails, stored files are deleted to prevent orphaned data.
struct AddImageFromURLCommand: Command {

    typealias Input = AddImageFromURLInput

    typealias Output = Image

    private let client: Client

    private let database: Database

    private let logger: Logger

    private let permission: AuthPermissionResolver<Void>

    private let storage: ImageService

    init(
        client: Client,
        database: Database,
        logger: Logger,
        permission: AuthPermissionResolver<Void>,
        storage: ImageService
    ) {
        self.client = client
        self.database = database
        self.logger = logger
        self.permission = permission
        self.storage = storage
    }

    func execute(_ input: AddImageFromURLInput) async throws -> Image {
        let user = try await permission.grant()

        guard let url = URL(string: input.url) else {
            throw Abort(.badRequest, reason: "Invalid image URL")
        }

        let response = try await client.get(URI(string: url.absoluteString))

        guard response.status == .ok else {
            throw Abort(.badGateway, reason: "The address couldn't be loaded.")
        }

        guard let body = response.body else {
            throw Abort(.badGateway, reason: "Image fetch failed. Response body is empty")
        }

        let meta = try await storage.store(Data(buffer: body))

        let image = Image(
            alt: input.alt,
            key: meta.key,
            thumbnailKey: meta.thumbnailKey,
            size: meta.size,
            ownerID: user.id!,
            sourceURL: input.url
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

extension CommandFactory<AddImageFromURLInput, Image> {

    static var addImageFromURL: Self {
        CommandFactory { request in
            AddImageFromURLCommand(
                client: request.publicWebClient,
                database: request.commandDB,
                logger: request.application.logger,
                permission: request.permissions.gallery.create,
                storage: request.application.imageService!
            )
            .logged(logger: request.logger)
        }
    }
}
