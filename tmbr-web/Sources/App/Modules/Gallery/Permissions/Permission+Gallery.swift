import Foundation
import WebCore
import WebAuth
import Vapor
import Fluent

extension AuthPermission<Void> {
    static var createImage: AuthPermission<Void> {
        .create("Only authors can add images.")
    }

    /// Finds every author's images, so a cover that is already stored isn't downloaded again.
    static var lookupImage: AuthPermission<Void> {
        .create("Only authors can look up images.")
    }
}

extension AuthPermission<QueryBuilder<Image>> {

    /// Authors see their own images, admins see all.
    static var listImages: AuthPermission<QueryBuilder<Image>> {
        AuthPermission<QueryBuilder<Image>> { user, query in
            switch user.role {
            case .admin:
                break
            case .author:
                query.filter(\.$owner.$id == user.userID)
            case .standard:
                throw Abort(.forbidden, reason: "Only authors can see the gallery.")
            }
        }
    }
}

extension AuthPermission<Image> {
    
    static var accessImage: AuthPermission<Image> {
        AuthPermission<Image>(
            "Only its owner can see an image's page."
        ) { user, image in
            image.$owner.id == user.userID || user.role == .admin
        }
    }
    
    static var deleteImage: AuthPermission<Image> {
        AuthPermission<Image>(
            "Only its owner can delete an image."
        ) { user, image in
            image.$owner.id == user.userID || user.role == .admin
        }
    }
    
    static var editImage: AuthPermission<Image> {
        AuthPermission<Image>(
            "Only its owner can update an image."
        ) { user, image in
            image.$owner.id == user.userID || user.role == .admin
        }
    }
}
