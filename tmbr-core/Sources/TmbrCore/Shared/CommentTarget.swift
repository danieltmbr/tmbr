import Foundation

/// What a comment is attached to.
///
/// Comments attach to a whole page-level entity: a post, or a catalogue item
/// (its `Preview`) — never to an individual note.
///
/// Encoded as `{"type": "post", "id": 12}` or `{"type": "catalogueItem", "id": "<uuid>"}`.
public enum CommentTarget: Hashable, Sendable {
    case post(PostID)
    case catalogueItem(PreviewID)
}

extension CommentTarget: Codable {

    private enum CodingKeys: String, CodingKey {
        case type
        case id
    }

    private enum Kind: String, Codable {
        case post
        case catalogueItem
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        switch try container.decode(Kind.self, forKey: .type) {
        case .post:
            self = .post(try container.decode(PostID.self, forKey: .id))
        case .catalogueItem:
            self = .catalogueItem(try container.decode(PreviewID.self, forKey: .id))
        }
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .post(let id):
            try container.encode(Kind.post, forKey: .type)
            try container.encode(id, forKey: .id)
        case .catalogueItem(let id):
            try container.encode(Kind.catalogueItem, forKey: .type)
            try container.encode(id, forKey: .id)
        }
    }
}
