import WebCore
import Vapor
import TmbrCore

struct ImageEditorViewModel: Encodable, Sendable {
        
    private let error: String?
    
    private let image: ImageViewModel
    
    private let submit: Form.Submit
    
    init(
        error: String? = nil,
        image: ImageViewModel,
        submit: Form.Submit
    ) {
        self.image = image
        self.error = error
        self.submit = submit
    }
}

extension Template where Model == ImageEditorViewModel {
    
    static let imageEditor = Template(name: "Gallery/image-editor")
}

extension Page {
    static var imageEditor: Page {
        Page(template: .imageEditor) { request in
            guard let imageID = request.parameters.get("imageID", as: ImageID.self) else {
                throw Abort(.badRequest, reason: "Image ID is incorrect or missing.")
            }
            let image = try await request.commands.gallery.fetch(imageID, for: .write)
            let model = ImageEditorViewModel(
                image: ImageViewModel(
                    imageID: imageID,
                    image: image
                ),
                submit: Form.Submit(
                    action: "/gallery/\(imageID)/edit",
                    label: "Save"
                )
            )
            return model
        }
        .noStore()
    }
}
