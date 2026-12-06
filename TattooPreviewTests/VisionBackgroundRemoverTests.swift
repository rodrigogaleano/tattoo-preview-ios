import CoreGraphics
import Testing
@testable import TattooPreview

struct VisionBackgroundRemoverTests {
    /// Quadrado claro em fundo branco opaco, como foto de um desenho.
    private func opaqueImage(drawingDisk: Bool) throws -> CGImage {
        let size = 256
        let context = try #require(CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: size, height: size))
        if drawingDisk {
            context.setFillColor(red: 0.8, green: 0.1, blue: 0.1, alpha: 1)
            context.fillEllipse(in: CGRect(x: 64, y: 64, width: 128, height: 128))
        }
        return try #require(context.makeImage())
    }

    @Test func detectsTransparency() throws {
        let transparent = try TattooImageDecoder.decode(try TestImages.png(width: 8, height: 8))

        #expect(VisionBackgroundRemover.hasTransparency(transparent))
        #expect(!VisionBackgroundRemover.hasTransparency(try opaqueImage(drawingDisk: true)))
    }

    @Test func keepsArtworkThatAlreadyHasTransparency() async throws {
        let transparent = try TattooImageDecoder.decode(try TestImages.png(width: 8, height: 8))

        let result = await VisionBackgroundRemover().removingBackground(from: transparent)

        #expect(result === transparent)
    }

    @Test func keepsImageWithoutASubject() async throws {
        let blank = try opaqueImage(drawingDisk: false)

        let result = await VisionBackgroundRemover().removingBackground(from: blank)

        #expect(result === blank)
    }
}
