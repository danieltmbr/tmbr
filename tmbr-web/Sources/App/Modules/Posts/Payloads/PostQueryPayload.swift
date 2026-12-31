import Foundation
import TmbrCore

struct PostQueryPayload: Decodable, Sendable {
    let term: String?

    let types: Set<String>?
}

extension PostQueryPayload {
    /// `nil` when there is nothing to filter by. Like in the catalogue, unknown types are ignored.
    var selectedTypes: Set<PostType>? {
        let known = Set((types ?? []).compactMap(PostType.init(rawValue:)))
        return known.isEmpty ? nil : known
    }
}
