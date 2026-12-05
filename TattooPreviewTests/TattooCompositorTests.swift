import CoreGraphics
import Foundation
import Testing
@testable import TattooPreview

struct TattooCompositorTests {
    private let size = 64

    private func blackSquare() throws -> CGImage {
        let context = try #require(CGContext(
            data: nil, width: 4, height: 4, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 4, height: 4))
        return try #require(context.makeImage())
    }

    /// Valor do canal vermelho no pixel cujo centro fica em `uv` (V de baixo para cima).
    private func red(in image: CGImage, at uv: SIMD2<Float>) throws -> UInt8 {
        let data = try #require(image.dataProvider?.data as Data?)
        let column = Int(uv.x * Float(image.width))
        let row = image.height - 1 - Int(uv.y * Float(image.height))
        return data[row * image.bytesPerRow + column * image.bitsPerPixel / 8]
    }

    private func tattoo(at uv: SIMD2<Float>, opacity: Float = 1) throws -> Tattoo {
        Tattoo(
            artwork: TattooArtwork(image: try blackSquare()),
            placement: TattooPlacement(uv: uv, uvUnitsPerMeter: 2.5, width: 0.1, rotation: 0, opacity: opacity)
        )
    }

    private func compose(uv: SIMD2<Float>, opacity: Float = 1) throws -> CGImage {
        try #require(TattooCompositor.compose([try tattoo(at: uv, opacity: opacity)], size: size))
    }

    @Test func darkensPlacementAndKeepsRestWhite() throws {
        let image = try compose(uv: [0.5, 0.5])

        #expect(try red(in: image, at: [0.5, 0.5]) < 10)
        #expect(try red(in: image, at: [0.05, 0.05]) == 255)
    }

    @Test func opacityBlendsTowardsWhite() throws {
        let value = try red(in: try compose(uv: [0.5, 0.5], opacity: 0.5), at: [0.5, 0.5])

        #expect((110...145).contains(value))
    }

    @Test func vCoordinateGrowsUpwards() throws {
        let image = try compose(uv: [0.25, 0.8])

        #expect(try red(in: image, at: [0.25, 0.8]) < 10)
        #expect(try red(in: image, at: [0.25, 0.2]) == 255)
    }

    @Test func drawsEveryTattoo() throws {
        let image = try #require(TattooCompositor.compose(
            [try tattoo(at: [0.25, 0.25]), try tattoo(at: [0.75, 0.75])], size: size
        ))

        #expect(try red(in: image, at: [0.25, 0.25]) < 10)
        #expect(try red(in: image, at: [0.75, 0.75]) < 10)
        #expect(try red(in: image, at: [0.25, 0.75]) == 255)
    }

    @Test func overlappingTattoosMultiply() throws {
        let image = try #require(TattooCompositor.compose(
            [try tattoo(at: [0.5, 0.5], opacity: 0.5), try tattoo(at: [0.5, 0.5], opacity: 0.5)], size: size
        ))

        #expect((50...80).contains(try red(in: image, at: [0.5, 0.5])))
    }

    @Test func highlightOutlinesOnlyTheSelectedTattoo() throws {
        let selected = try tattoo(at: [0.25, 0.5])
        let other = try tattoo(at: [0.75, 0.5])
        let image = try #require(TattooCompositor.compose([selected, other], highlighting: selected.id, size: 2048))

        // A arte ocupa ±0,125 em UV. Logo à esquerda de cada uma, só a selecionada tem contorno.
        // O traço é tracejado, então procura ao longo da borda.
        let samples = stride(from: Float(0.4), through: 0.6, by: 0.002)
        let selectedEdge = try samples.map { try red(in: image, at: [0.125 - 1.5 / 2048, $0]) }
        let otherEdge = try samples.map { try red(in: image, at: [0.625 - 1.5 / 2048, $0]) }
        #expect((selectedEdge.min() ?? 255) < 100)
        #expect(otherEdge.allSatisfy { $0 == 255 })
    }
}
