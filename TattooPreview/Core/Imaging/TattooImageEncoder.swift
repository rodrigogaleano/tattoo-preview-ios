import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// PNG preserva a transparência da arte, que o multiply precisa.
nonisolated enum TattooImageEncoder {
    static func png(_ image: CGImage) -> Data? {
        let data = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return data as Data
    }
}
