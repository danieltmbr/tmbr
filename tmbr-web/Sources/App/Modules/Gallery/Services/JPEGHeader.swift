import Foundation

/// What a JPEG says about its pixels, in the segments before them.
struct JPEGHeader {

    private struct Segment {
        let marker: UInt8
        let content: ArraySlice<UInt8>
    }

    private let segments: [Segment]

    /// `nil` when it isn't a JPEG.
    init?(_ data: Data) {
        let bytes = [UInt8](data.prefix(256 * 1024))
        guard bytes.starts(with: [0xFF, 0xD8]) else { return nil }

        // Each segment is FF, its marker, two bytes of length, and its content. The pixels start at DA.
        var segments: [Segment] = []
        var index = 2
        while index + 4 <= bytes.count, bytes[index] == 0xFF, bytes[index + 1] != 0xDA {
            let end = index + 2 + (Int(bytes[index + 2]) << 8 | Int(bytes[index + 3]))
            guard end >= index + 4, end <= bytes.count else { break }
            segments.append(Segment(marker: bytes[index + 1], content: bytes[(index + 4)..<end]))
            index = end
        }
        self.segments = segments
    }

    /// The content of the EXIF segment.
    var exif: [UInt8]? {
        let name = Array("Exif\0\0".utf8)
        return segments.first { $0.marker == 0xE1 && $0.content.starts(with: name) }
            .map { Array($0.content.dropFirst(name.count)) }
    }

    /// The segments with the colour profile, ready to be put in another JPEG. Phones save more saturated
    /// colours than a file without a profile can have. Empty when there is none, or it isn't for RGB.
    var rgbColorProfile: Data {
        let name = Array("ICC_PROFILE\0".utf8)
        let profile = segments.filter { $0.marker == 0xE2 && $0.content.starts(with: name) }
        // Two bytes number the segments, and the kind of colours is at 16 in the profile.
        guard let first = profile.first,
              first.content.dropFirst(name.count + 2 + 16).starts(with: Array("RGB ".utf8)) else { return Data() }
        return profile.reduce(into: Data()) { data, segment in
            let length = segment.content.count + 2
            data.append(contentsOf: [0xFF, segment.marker, UInt8(length >> 8), UInt8(length & 0xFF)])
            data.append(contentsOf: segment.content)
        }
    }
}
