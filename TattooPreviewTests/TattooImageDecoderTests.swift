import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import TattooPreview

struct TattooImageDecoderTests {
    @Test func decodesPNGKeepingSizeAndAlpha() throws {
        let image = try TattooImageDecoder.decode(try TestImages.png(width: 40, height: 20))

        #expect(image.width == 40)
        #expect(image.height == 20)
        #expect(![.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo))
    }

    @Test func downsamplesKeepingAspectRatio() throws {
        let image = try TattooImageDecoder.decode(try TestImages.png(width: 400, height: 200), maxPixelSize: 100)

        #expect(image.width == 100)
        #expect(image.height == 50)
    }

    @Test func rejectsDataThatIsNotAnImage() {
        #expect(throws: TattooImageError.unreadable) {
            try TattooImageDecoder.decode(Data("not an image".utf8))
        }
    }
}

enum TestImages {
    /// PNG com metade da largura opaca e metade transparente.
    static func png(width: Int, height: Int) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: width / 2, height: height))
        let image = try #require(context.makeImage())

        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        )
        CGImageDestinationAddImage(destination, image, nil)
        try #require(CGImageDestinationFinalize(destination))
        return data as Data
    }
}

struct TattooImageEncoderTests {
    @Test func pngRoundTripKeepsSize() throws {
        let image = try TattooImageDecoder.decode(try TestImages.png(width: 40, height: 20))

        let png = try #require(TattooImageEncoder.png(image))

        let decoded = try TattooImageDecoder.decode(png)
        #expect(decoded.width == 40)
        #expect(decoded.height == 20)
    }
}
