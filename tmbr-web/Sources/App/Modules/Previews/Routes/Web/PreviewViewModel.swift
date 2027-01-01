import Foundation

struct PreviewViewModel: Encodable, Sendable {

    let primaryInfo: String

    let secondaryInfo: String?

    let thumbnailURL: String?

    let href: String

    let created: String

    let isNoteMatch: Bool

    init(preview: Preview, isNoteMatch: Bool = false) {
        primaryInfo = preview.primaryInfo
        secondaryInfo = preview.secondaryInfo
        thumbnailURL = preview.image?.thumbnailPath
        if let parentID = preview.parentID, let route = preview.catalogueCategory?.route {
            href = "/\(route)/\(parentID)"
        } else {
            href = "/catalogue/item/\(preview.id!)"
        }
        created = (preview.createdAt).formatted(.publishDate)
        self.isNoteMatch = isNoteMatch
    }
}
