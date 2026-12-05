import CoreGraphics
import Foundation

/// Compõe as tatuagens sobre uma textura de pele neutra (branca) em multiply.
/// O tom de pele entra depois, como tint do material: branco × tinta × tom = pele × tinta.
nonisolated enum TattooCompositor {
    /// Contorno da tatuagem selecionada, em fração da textura.
    static let highlightLineWidth: CGFloat = 0.002

    /// Desenha na ordem da lista: as últimas ficam por cima.
    static func compose(_ tattoos: [Tattoo], highlighting selectedID: UUID? = nil, size: Int) -> CGImage? {
        guard let context = CGContext(
            data: nil,
            width: size,
            height: size,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }

        let extent = CGFloat(size)
        context.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: extent, height: extent))
        context.interpolationQuality = .high

        for tattoo in tattoos {
            let rect = rect(of: tattoo, extent: extent)
            context.saveGState()
            transform(context, to: tattoo.placement, extent: extent)
            context.setBlendMode(.multiply)
            context.setAlpha(CGFloat(tattoo.placement.opacity))
            context.draw(tattoo.artwork.image, in: rect)
            context.restoreGState()
        }

        if let selected = tattoos.first(where: { $0.id == selectedID }) {
            context.saveGState()
            transform(context, to: selected.placement, extent: extent)
            context.setStrokeColor(red: 0, green: 0.48, blue: 1, alpha: 1)
            context.setLineWidth(max(1, highlightLineWidth * extent))
            context.setLineDash(phase: 0, lengths: [6 * highlightLineWidth * extent, 4 * highlightLineWidth * extent])
            context.stroke(rect(of: selected, extent: extent))
            context.restoreGState()
        }

        return context.makeImage()
    }

    // CGContext tem origem embaixo à esquerda, igual ao UV do USD: sem inverter V.
    private static func transform(_ context: CGContext, to placement: TattooPlacement, extent: CGFloat) {
        context.translateBy(x: CGFloat(placement.uv.x) * extent, y: CGFloat(placement.uv.y) * extent)
        context.rotate(by: CGFloat(placement.rotation))
    }

    private static func rect(of tattoo: Tattoo, extent: CGFloat) -> CGRect {
        let size = tattoo.uvSize
        let width = CGFloat(size.x) * extent
        let height = CGFloat(size.y) * extent
        return CGRect(x: -width / 2, y: -height / 2, width: width, height: height)
    }
}
