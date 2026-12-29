import TmbrCore
import Vapor

extension CommentPayload: @retroactive Content {}
extension CommentModerationPayload: @retroactive Content {}
extension DisplayNamePayload: @retroactive Content {}
