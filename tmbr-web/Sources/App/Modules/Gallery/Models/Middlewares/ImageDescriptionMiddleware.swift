import Fluent
import WebCore

/// Saves the descriptions photos get in a text, `![A description](/gallery/data/…)`, in the gallery too.
/// Only for photos of the writer that don't have a description yet: another text can describe the
/// same photo differently, and what was written in the gallery stays.
struct ImageDescriptionMiddleware<M: Model>: AsyncModelMiddleware {

    let text: @Sendable (M) -> String
    let ownerID: @Sendable (M) -> Int

    func create(model: M, on db: any Database, next: any AnyAsyncModelResponder) async throws {
        try await next.create(model, on: db)
        try await saveDescriptions(of: model, on: db)
    }

    func update(model: M, on db: any Database, next: any AnyAsyncModelResponder) async throws {
        try await next.update(model, on: db)
        try await saveDescriptions(of: model, on: db)
    }

    private func saveDescriptions(of model: M, on db: any Database) async throws {
        let descriptions = Dictionary(
            MarkdownFormatter.imageDescriptions(in: text(model)).compactMap { address, description in
                Image.key(inAddress: address).map { ($0, description) }
            },
            uniquingKeysWith: { first, _ in first }
        )
        guard !descriptions.isEmpty else { return }
        let images = try await Image.query(on: db)
            .filter(\.$key ~~ Array(descriptions.keys))
            .filter(\.$owner.$id == ownerID(model))
            .all()
        for image in images where !image.hasDescription {
            image.alt = descriptions[image.key]
            try await image.update(on: db)
        }
    }
}

private extension Image {

    /// Uploads used to get the name of their file, which is not a description.
    var hasDescription: Bool {
        guard let alt = alt?.trimmed, !alt.isEmpty else { return false }
        return !alt.isCameraFileName
    }
}
