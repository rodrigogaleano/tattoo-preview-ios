import CoreGraphics
import Testing
@testable import TattooPreview

struct TattooInkExtractorTests {
    private let size = 200

    /// Pele com luz mais forte à direita e, se pedido, um "L" de tinta: traço vertical com um pé
    /// para a direita embaixo. Coordenadas com origem em cima.
    func skinPhoto(ink: CGColor? = CGColor(gray: 0.08, alpha: 1)) throws -> CGImage {
        let context = try #require(CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        for column in 0..<size {
            let light = 0.7 + 0.3 * CGFloat(column) / CGFloat(size - 1)
            context.setFillColor(red: 0.85 * light, green: 0.66 * light, blue: 0.52 * light, alpha: 1)
            context.fill(CGRect(x: column, y: 0, width: 1, height: size))
        }
        if let ink {
            context.setFillColor(ink)
            fillTopLeft(CGRect(x: 60, y: 40, width: 6, height: 100), in: context)
            fillTopLeft(CGRect(x: 60, y: 134, width: 60, height: 6), in: context)
        }
        return try #require(context.makeImage())
    }

    private func fillTopLeft(_ rect: CGRect, in context: CGContext) {
        context.fill(CGRect(x: rect.minX, y: CGFloat(size) - rect.maxY, width: rect.width, height: rect.height))
    }

    @Test func keepsTheInkAndDropsTheSkin() throws {
        let ink = try #require(TattooInkExtractor.extract(from: try skinPhoto(), settings: .init()))

        // Recortada em volta do "L" (60×100), com uma folga pequena.
        #expect((60...80).contains(ink.width))
        #expect((100...120).contains(ink.height))
        let padding = (ink.width - 60) / 2
        let stroke = pixel(ink, column: padding + 3, row: ink.height / 2)
        #expect(stroke[3] > 200)
        #expect(stroke[0] < 60)
        // Pele entre o traço e a borda direita, com a luz variando, fica transparente.
        #expect(pixel(ink, column: ink.width - padding - 5, row: ink.height / 3)[3] < 15)
        // O pé do "L" fica embaixo: a imagem não sai de cabeça para baixo.
        #expect(pixel(ink, column: ink.width - padding - 5, row: ink.height - padding - 3)[3] > 200)
    }

    @Test func keepsTheColorOfColoredInk() throws {
        let ink = try #require(TattooInkExtractor.extract(
            from: try skinPhoto(ink: CGColor(srgbRed: 0.7, green: 0.1, blue: 0.1, alpha: 1)), settings: .init()
        ))

        let padding = (ink.width - 60) / 2
        let stroke = pixel(ink, column: padding + 3, row: ink.height / 2)
        #expect(stroke[3] > 150)
        #expect(stroke[0] > stroke[1] + 60)
    }

    @Test func plainSkinHasNoInk() throws {
        #expect(TattooInkExtractor.extract(from: try skinPhoto(ink: nil), settings: .init()) == nil)
    }

    @Test func straightensTheQuadIntoARectangle() throws {
        let photo = try skinPhoto()
        let quad = TattooInkExtractor.Quad(
            topLeft: CGPoint(x: 0.1, y: 0.2), topRight: CGPoint(x: 0.6, y: 0.2),
            bottomRight: CGPoint(x: 0.6, y: 0.8), bottomLeft: CGPoint(x: 0.1, y: 0.8)
        )

        let straight = try #require(TattooInkExtractor.straighten(photo, to: quad, maxPixelSize: 1_024))

        #expect(abs(straight.width - 100) <= 2)
        #expect(abs(straight.height - 120) <= 2)
    }

    @Test func straightenLimitsTheSize() throws {
        let straight = try #require(TattooInkExtractor.straighten(
            try skinPhoto(), to: .inset(by: 0), maxPixelSize: 64
        ))

        #expect(max(straight.width, straight.height) <= 64)
    }

    private func pixel(_ image: CGImage, column: Int, row: Int) -> [UInt8] {
        var pixel = [UInt8](repeating: 0, count: 4)
        let context = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        let frame = CGRect(x: -column, y: -(image.height - 1 - row), width: image.width, height: image.height)
        context?.draw(image, in: frame)
        return pixel
    }
}
