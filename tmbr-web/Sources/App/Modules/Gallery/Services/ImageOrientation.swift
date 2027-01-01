import Foundation

/// How a photo has to be turned to be shown upright. Cameras store the pixels as the sensor saw them,
/// and only note in the file (EXIF) how the camera was held.
struct ImageOrientation {

    /// 1 to 8, as defined by EXIF.
    private let value: Int

    /// Whether the photo is shown on its side compared to its pixels, so its width is their height.
    var swapsSides: Bool { value >= 5 }

    /// `nil` when it isn't a JPEG, or doesn't say.
    init?(jpeg data: Data) {
        let bytes = [UInt8](data.prefix(256 * 1024))
        guard bytes.starts(with: [0xFF, 0xD8]) else { return nil }

        // A JPEG is a list of segments: FF, type, two bytes of length, content. The pixels start at DA.
        var index = 2
        while index + 4 <= bytes.count, bytes[index] == 0xFF, bytes[index + 1] != 0xDA {
            let length = Int(bytes[index + 2]) << 8 | Int(bytes[index + 3])
            let end = index + 2 + length
            guard length >= 2, end <= bytes.count else { return nil }
            let content = bytes[(index + 4)..<end]
            if bytes[index + 1] == 0xE1, content.starts(with: Array("Exif\0\0".utf8)) {
                self.init(tiff: Array(content.dropFirst(6)))
                return
            }
            index = end
        }
        return nil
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
                self.value = value
                return
            }
        }
        return nil
    }
}
