import Foundation

/// How a photo has to be turned to be shown upright. Cameras store the pixels as the sensor saw them,
/// and only note in the file (EXIF) how the camera was held.
struct ImageOrientation {

    /// 1 to 8, as defined by EXIF.
    private let value: Int

    var isUpright: Bool { value == 1 }

    /// Whether the photo is shown on its side compared to its pixels, so its width is their height.
    private var swapsSides: Bool { value >= 5 }

    static let upright = ImageOrientation(value: 1)

    private init(value: Int) {
        self.value = value
    }

    /// Upright when it isn't a JPEG, or doesn't say.
    init(of data: Data) {
        self = JPEGHeader(data)?.exif.flatMap(ImageOrientation.init(tiff:)) ?? .upright
    }

    private init?(tiff: [UInt8]) {
        let isLittleEndian = tiff.starts(with: Array("II".utf8))
        func number(at index: Int, bytes count: Int) -> Int? {
            guard index >= 0, index + count <= tiff.count else { return nil }
            let bytes = tiff[index..<(index + count)]
            return (isLittleEndian ? bytes.reversed() : Array(bytes)).reduce(0) { $0 << 8 | Int($1) }
        }
        guard let directory = number(at: 4, bytes: 4), let count = number(at: directory, bytes: 2) else { return nil }
        for entry in 0..<count {
            let start = directory + 2 + entry * 12
            guard let tag = number(at: start, bytes: 2) else { return nil }
            if tag == 0x0112 {
                guard let value = number(at: start + 8, bytes: 2), (1...8).contains(value) else { return nil }
                self.init(value: value)
                return
            }
        }
        return nil
    }

    /// The size the photo is shown at, from the size of its pixels.
    func upright(_ size: CGSize) -> CGSize {
        swapsSides ? CGSize(width: size.height, height: size.width) : size
    }

    /// Turns pixels of four bytes each.
    func upright(_ pixels: Data, width: Int, height: Int) -> Data {
        guard !isUpright else { return pixels }
        let (newWidth, newHeight) = swapsSides ? (height, width) : (width, height)
        var result = Data(count: newWidth * newHeight * 4)
        result.withUnsafeMutableBytes { target in
            pixels.withUnsafeBytes { source in
                for y in 0..<newHeight {
                    for x in 0..<newWidth {
                        let (oldX, oldY) = switch value {
                        case 2: (width - 1 - x, y)
                        case 3: (width - 1 - x, height - 1 - y)
                        case 4: (x, height - 1 - y)
                        case 5: (y, x)
                        case 6: (y, height - 1 - x)
                        case 7: (width - 1 - y, height - 1 - x)
                        default: (width - 1 - y, x)
                        }
                        let pixel = source.loadUnaligned(fromByteOffset: (oldY * width + oldX) * 4, as: UInt32.self)
                        target.storeBytes(of: pixel, toByteOffset: (y * newWidth + x) * 4, as: UInt32.self)
                    }
                }
            }
        }
        return result
    }
}
