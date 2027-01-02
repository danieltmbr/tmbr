import Vapor
import Foundation
import WebAuth
import TmbrCore

struct PlaylistPayload: Decodable, Sendable {

    let access: Access

    let artwork: ImageID?

    let description: String?

    let notes: [NotePayload]?

    let resourceURLs: [String]

    let title: String
}
