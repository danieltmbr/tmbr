import Fluent
import Vapor

/// Makes the page version of photos that were uploaded before there was one, and corrects the size and
/// thumbnail of those stored on their side: `Backend prepare-photos --env production`.
///
/// Originals stay as they are. It can be stopped and started again: finished photos are skipped.
struct PreparePhotosCommand: AsyncCommand {

    struct Signature: CommandSignature {}

    let help = "Makes the page version of photos that don't have one yet."

    func run(using context: CommandContext, signature: Signature) async throws {
        let app = context.application
        guard let service = app.imageService else {
            throw Abort(.internalServerError, reason: "Image storage isn't set up.")
        }
        let images = try await Image.query(on: app.db)
            .filter(\.$pageKey == nil)
            .filter(\.$key ~= ".\(MediaContentType.jpeg.fileExtension)")
            .sort(\.$id)
            .all()

        var (made, failed) = (0, 0)
        // One at a time: an open photo takes about 100 MB of memory.
        for image in images {
            do {
                let metadata = try await service.makePageVersion(of: image.metadata)
                guard metadata.pageKey != nil else { continue } // small enough as it is
                image.update(metadata)
                try await image.save(on: app.db)
                made += 1
                context.console.print("\(image.key): done")
            } catch {
                failed += 1
                context.console.error("\(image.key): \(error)")
            }
        }
        context.console.print("\(images.count) checked, \(made) made, \(failed) failed.")
    }
}
