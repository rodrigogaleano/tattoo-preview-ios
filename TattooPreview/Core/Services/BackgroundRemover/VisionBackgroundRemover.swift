import CoreGraphics
import CoreImage
import Vision

/// Recorta o objeto principal da foto com o recorte de objetos do iOS, no aparelho, e corta a
/// imagem nos limites dele. Arte que já tem transparência fica como veio: quem a fez já escolheu
/// o que é fundo. Se o Vision não achar um objeto (traço solto em papel branco, por exemplo),
/// a imagem também fica como veio: o multiply já some com o branco na pele.
nonisolated struct VisionBackgroundRemover: ArtworkBackgroundRemover {
    @concurrent
    func removingBackground(from image: CGImage) async -> CGImage {
        guard !Self.hasTransparency(image) else { return image }
        let request = VNGenerateForegroundInstanceMaskRequest()
        let handler = VNImageRequestHandler(cgImage: image)
        guard (try? handler.perform([request])) != nil,
              let observation = request.results?.first,
              let masked = try? observation.generateMaskedImage(
                ofInstances: observation.allInstances,
                from: handler,
                croppedToInstancesExtent: true
              )
        else { return image }
        let ciImage = CIImage(cvPixelBuffer: masked)
        return CIContext().createCGImage(ciImage, from: ciImage.extent) ?? image
    }

    /// Se algum pixel não é totalmente opaco.
    static func hasTransparency(_ image: CGImage) -> Bool {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast:
            return false
        default:
            break
        }
        let width = image.width
        let height = image.height
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return false }
        return stride(from: 3, to: pixels.count, by: 4).contains { pixels[$0] < 255 }
    }
}
