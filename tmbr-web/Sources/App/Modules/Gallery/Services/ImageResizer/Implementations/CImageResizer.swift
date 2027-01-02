import Foundation
import ImageResize
import ImageResizeC

struct CImageResizer: ImageResizer {
    
    func dimensions(of data: Data) -> CGSize {
        ImageResize.dimensions(of: data)
    }
    
    func resize(_ data: Data, to size: CGSize) -> Data? {
        guard size.width > 0, size.height > 0 else { return nil }
        
        guard let src = ImageResize.decodeToRGBA(data) else { return nil }
        
        let target = fittedSize(source: CGSize(width: src.width, height: src.height), max: size)
        
        guard let dst = ImageResize.resizeRGBA(src, to: Int(target.width), Int(target.height)) else { return nil }

        return ImageResize.encodePNG(dst)
    }
    
    func photo(_ jpeg: Data, fitting size: CGSize) -> Data? {
        guard let source = ImageResize.decodeToRGBA(jpeg) else { return nil }
        let orientation = ImageOrientation(of: jpeg)
        let pixels = CGSize(width: source.width, height: source.height)
        let shown = orientation.upright(pixels)
        let scale = min(1, size.width / shown.width, size.height / shown.height)
        let (width, height) = (max(1, Int(pixels.width * scale)), max(1, Int(pixels.height * scale)))
        guard let resized = ImageResize.resizeRGBA(source, to: width, height) else { return nil }

        let upright = orientation.upright(resized.data, width: width, height: height)
        let result = orientation.upright(CGSize(width: width, height: height))
        guard var photo = encodeJPEG(upright, width: Int(result.width), height: Int(result.height)) else { return nil }
        // The encoder starts every file with the same 20 bytes. The profile comes after them.
        photo.insert(contentsOf: JPEGHeader(jpeg)?.rgbColorProfile ?? Data(), at: 20)
        return photo
    }

    /// `ImageResize` only writes PNGs, which are as large as the original photo, but its C library can do this too.
    private func encodeJPEG(_ pixels: Data, width: Int, height: Int) -> Data? {
        var result = Data()
        let success = pixels.withUnsafeBytes { pixels in
            withUnsafeMutablePointer(to: &result) { result in
                stbi_write_jpg_to_func({ context, bytes, count in
                    guard let context, let bytes else { return }
                    context.assumingMemoryBound(to: Data.self).pointee
                        .append(bytes.assumingMemoryBound(to: UInt8.self), count: Int(count))
                }, result, Int32(width), Int32(height), 4, pixels.baseAddress, 80)
            }
        }
        return success == 0 ? nil : result
    }

    // MARK: - Resize helpers
    private func fittedSize(source: CGSize, max maxSize: CGSize) -> CGSize {
        let sw = source.width, sh = source.height
        let mw = maxSize.width, mh = maxSize.height
        guard sw > 0, sh > 0, mw > 0, mh > 0 else { return .zero }
        let scale = min(mw / sw, mh / sh)
        return CGSize(
            width: max(1, floor(sw * scale)),
            height: max(1, floor(sh * scale))
        )
    }
}
