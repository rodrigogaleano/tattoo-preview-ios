import CoreGraphics
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation

/// Tira a tatuagem de uma foto de pele. Uma foto de tatuagem é, grosso modo, pele × tinta: estima a
/// cor da pele em cada ponto (apagando os traços escuros e borrando) e divide a foto por ela. A pele
/// vira branco, que o multiply ignora no corpo, e sobra a tinta, com transparência onde não há.
/// Funciona com traço escuro; áreas pintadas maiores que a espessura do traço viram "pele".
nonisolated enum TattooInkExtractor {
    /// Quatro cantos da tatuagem na foto, em fração da imagem, com origem no canto de cima.
    struct Quad: Equatable {
        var topLeft: CGPoint
        var topRight: CGPoint
        var bottomRight: CGPoint
        var bottomLeft: CGPoint

        /// Retângulo afastado das bordas por `margin` de cada lado.
        static func inset(by margin: CGFloat) -> Quad {
            Quad(
                topLeft: CGPoint(x: margin, y: margin),
                topRight: CGPoint(x: 1 - margin, y: margin),
                bottomRight: CGPoint(x: 1 - margin, y: 1 - margin),
                bottomLeft: CGPoint(x: margin, y: 1 - margin)
            )
        }
    }

    struct Settings: Equatable {
        static let cleanupRange = 0.0...0.4
        static let strokeWidthRange = 0.01...0.1

        /// Quanto de escurecimento ainda conta como pele (textura, sombra leve).
        var cleanup = 0.12
        /// Traço mais grosso que isso, em fração do lado menor, é tomado por pele.
        var strokeWidth = 0.03
    }

    /// Desentorta o quadrilátero num retângulo, reduzido ao tamanho que a arte usa.
    static func straighten(_ image: CGImage, to quad: Quad, maxPixelSize: Int) -> CGImage? {
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        func point(_ normalized: CGPoint) -> CGPoint {
            CGPoint(x: normalized.x * width, y: (1 - normalized.y) * height)
        }
        let filter = CIFilter.perspectiveCorrection()
        filter.inputImage = CIImage(cgImage: image)
        filter.topLeft = point(quad.topLeft)
        filter.topRight = point(quad.topRight)
        filter.bottomRight = point(quad.bottomRight)
        filter.bottomLeft = point(quad.bottomLeft)
        guard var output = filter.outputImage, !output.extent.isEmpty else { return nil }
        let scale = min(1, CGFloat(maxPixelSize) / max(output.extent.width, output.extent.height))
        if scale < 1 {
            output = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        }
        let extent = output.extent.integral
        return context.createCGImage(output, from: extent)
    }

    /// A tinta da foto, recortada nos limites dela. Nil quando não sobra tinta.
    static func extract(from image: CGImage, settings: Settings) -> CGImage? {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0,
              let photo = pixels(of: CIImage(cgImage: image), width: width, height: height),
              let skin = pixels(of: skinEstimate(image, settings: settings), width: width, height: height)
        else { return nil }

        var ink = [UInt8](repeating: 0, count: width * height * 4)
        let threshold = Float(settings.cleanup)
        for index in stride(from: 0, to: ink.count, by: 4) {
            var ratio = SIMD3<Float>(repeating: 1)
            for channel in 0..<3 {
                let skinValue = max(Float(skin[index + channel]), 1)
                ratio[channel] = min(Float(photo[index + channel]) / skinValue, 1)
            }
            // Escuridão pelo canal mais escuro: tinta colorida escurece pelo menos um canal.
            let darkness = 1 - ratio.min()
            guard darkness > 0 else { continue }
            let alpha = darkness * smoothstep(threshold, threshold + 0.1, darkness)
            guard alpha > 0 else { continue }
            // Cor que, aplicada com essa opacidade em multiply, devolve o que a foto mostrava.
            let color = (ratio - SIMD3(repeating: 1 - darkness)) / darkness
            for channel in 0..<3 {
                ink[index + channel] = UInt8((color[channel] * alpha * 255).rounded())
            }
            ink[index + 3] = UInt8((alpha * 255).rounded())
        }
        guard let bounds = opaqueBounds(of: ink, width: width, height: height) else { return nil }
        return makeImage(ink, width: width, height: height)?.cropping(to: bounds)
    }

    private static let context = CIContext()
    private static let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()

    /// Apaga os traços escuros com um filtro de máximo e borra o que sobra. Roda em escala menor:
    /// a pele varia devagar e o filtro de máximo fica caro com raio grande.
    private static func skinEstimate(_ image: CGImage, settings: Settings) -> CIImage {
        let source = CIImage(cgImage: image)
        let radius = max(1, settings.strokeWidth * Double(min(image.width, image.height)))
        let scale = min(1, 8 / radius)
        let maximum = CIFilter.morphologyMaximum()
        maximum.inputImage = source.clampedToExtent().transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        maximum.radius = Float(radius * scale)
        let blur = CIFilter.gaussianBlur()
        blur.inputImage = maximum.outputImage
        blur.radius = Float(radius * scale * 2)
        let estimate = blur.outputImage ?? source
        return estimate.transformed(by: CGAffineTransform(scaleX: 1 / scale, y: 1 / scale)).cropped(to: source.extent)
    }

    private static func pixels(of image: CIImage, width: Int, height: Int) -> [UInt8]? {
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        bytes.withUnsafeMutableBytes { buffer in
            guard let address = buffer.baseAddress else { return }
            context.render(
                image, toBitmap: address, rowBytes: width * 4,
                bounds: CGRect(x: 0, y: 0, width: width, height: height), format: .RGBA8, colorSpace: colorSpace
            )
        }
        return bytes
    }

    /// Retângulo com alguma tinta visível, com folga, em coordenadas de imagem (origem em cima).
    private static func opaqueBounds(of pixels: [UInt8], width: Int, height: Int) -> CGRect? {
        var minX = width
        var minY = height
        var maxX = -1
        var maxY = -1
        for row in 0..<height {
            for column in 0..<width where pixels[(row * width + column) * 4 + 3] > 12 {
                minX = min(minX, column)
                maxX = max(maxX, column)
                minY = min(minY, row)
                maxY = max(maxY, row)
            }
        }
        guard maxX >= minX else { return nil }
        let padding = max(2, min(width, height) / 50)
        return CGRect(
            x: max(0, minX - padding), y: max(0, minY - padding),
            width: min(width, maxX + padding + 1) - max(0, minX - padding),
            height: min(height, maxY + padding + 1) - max(0, minY - padding)
        )
    }

    private static func makeImage(_ pixels: [UInt8], width: Int, height: Int) -> CGImage? {
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
            space: colorSpace, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent
        )
    }

    private static func smoothstep(_ edge0: Float, _ edge1: Float, _ value: Float) -> Float {
        let progress = min(max((value - edge0) / (edge1 - edge0), 0), 1)
        return progress * progress * (3 - 2 * progress)
    }
}
