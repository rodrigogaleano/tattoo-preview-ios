import CoreGraphics
import Testing
import UIKit
@testable import TattooPreview

@MainActor
struct ExportComposerTests {
    private func view(width: Int, height: Int) throws -> CGImage {
        try TattooImageDecoder.decode(try TestImages.png(width: width, height: height))
    }

    @Test(arguments: ExportFormat.allCases)
    func outputHasTheFormatSize(_ format: ExportFormat) throws {
        let image = ExportComposer.compose(
            [try view(width: 10, height: 10)], format: format,
            background: .color(CGColor(gray: 1, alpha: 1)), watermark: "@estudio"
        )

        #expect(image.size.width == CGFloat(format.pixelSize.width))
        #expect(image.size.height == CGFloat(format.pixelSize.height))
        #expect(image.scale == 1)
    }

    @Test func sixViewsFillAGrid() throws {
        let views = try (0..<6).map { _ in try view(width: 10, height: 10) }

        let image = ExportComposer.compose(
            views, format: .stories, background: .transparent, watermark: nil,
            labels: ["I", "II", "III", "IV", "V", "VI"]
        )

        #expect(image.size == CGSize(width: 1_080, height: 1_920))
    }

    @Test func transparentBackgroundKeepsAlpha() throws {
        let image = ExportComposer.compose([], format: .square, background: .transparent, watermark: nil)

        let alpha = try #require(image.cgImage?.alphaInfo)
        #expect(alpha != .none && alpha != .noneSkipLast && alpha != .noneSkipFirst)
    }
}
