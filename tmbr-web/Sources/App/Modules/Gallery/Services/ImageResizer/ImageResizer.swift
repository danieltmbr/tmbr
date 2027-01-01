import Foundation

protocol ImageResizer: Sendable {
    
    func dimensions(of data: Data) -> CGSize
    
    func resize(_ data: Data, to size: CGSize) -> Data?

    /// An upright JPEG that fits in the size, with the colours of the original. Small photos aren't enlarged.
    func photo(_ jpeg: Data, fitting size: CGSize) -> Data?
}

extension ImageResizer {
    func resize(_ data: Data) -> Data? {
        resize(data, to: CGSize(width: 200, height: 200))
    }
}
