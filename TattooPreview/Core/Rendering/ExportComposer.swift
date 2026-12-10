import UIKit

/// Monta a imagem final: fundo, as fotos do avatar (lado a lado ou em grade), o rótulo de cada
/// foto e o @ do estúdio.
enum ExportComposer {
    static func compose(
        _ views: [CGImage],
        format: ExportFormat,
        background: ExportBackground,
        watermark: String?,
        labels: [String] = []
    ) -> UIImage {
        let size = CGSize(width: format.pixelSize.width, height: format.pixelSize.height)
        let rendererFormat = UIGraphicsImageRendererFormat()
        rendererFormat.scale = 1
        rendererFormat.opaque = background != .transparent
        return UIGraphicsImageRenderer(size: size, format: rendererFormat).image { context in
            draw(background, in: CGRect(origin: .zero, size: size), context: context.cgContext)
            let layout = ExportLayout(count: views.count, format: format)
            let cell = CGSize(width: size.width / CGFloat(layout.columns), height: size.height / CGFloat(layout.rows))
            for (index, view) in views.enumerated() {
                let frame = CGRect(
                    origin: CGPoint(x: cell.width * CGFloat(index % layout.columns),
                                    y: cell.height * CGFloat(index / layout.columns)),
                    size: cell
                )
                UIImage(cgImage: view).draw(in: frame)
                if index < labels.count { draw(label: labels[index], in: frame) }
            }
            if let watermark { draw(watermark, in: size, format: format) }
        }
    }

    private static func draw(_ background: ExportBackground, in rect: CGRect, context: CGContext) {
        switch background {
        case .color(let color):
            context.setFillColor(color)
            context.fill(rect)
        case .gradient(let top, let bottom):
            guard let gradient = CGGradient(
                colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                colors: [top, bottom] as CFArray,
                locations: [0, 1]
            ) else { return }
            context.drawLinearGradient(
                gradient,
                start: CGPoint(x: rect.midX, y: rect.minY),
                end: CGPoint(x: rect.midX, y: rect.maxY),
                options: []
            )
        case .photo(let photo):
            UIImage(cgImage: photo).draw(in: aspectFill(CGSize(width: photo.width, height: photo.height), in: rect))
        case .transparent:
            break
        }
    }

    /// No canto de cima da célula, na mesma cápsula do @.
    private static func draw(label: String, in frame: CGRect) {
        let text = NSAttributedString(string: label, attributes: [
            .font: UIFont.systemFont(ofSize: 32, weight: .semibold),
            .foregroundColor: UIColor.white
        ])
        let textSize = text.size()
        let padding = CGSize(width: 20, height: 10)
        let capsule = CGRect(
            x: frame.minX + 24, y: frame.minY + 24,
            width: textSize.width + padding.width * 2, height: textSize.height + padding.height * 2
        )
        UIColor.black.withAlphaComponent(0.45).setFill()
        UIBezierPath(roundedRect: capsule, cornerRadius: capsule.height / 2).fill()
        text.draw(at: CGPoint(x: capsule.minX + padding.width, y: capsule.minY + padding.height))
    }

    /// Embaixo, no centro, numa cápsula escura que lê em qualquer fundo. Nos Stories sobe mais,
    /// para não ficar sob o campo de resposta.
    private static func draw(_ watermark: String, in size: CGSize, format: ExportFormat) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.systemFont(ofSize: 40, weight: .semibold),
            .foregroundColor: UIColor.white
        ]
        let text = NSAttributedString(string: watermark, attributes: attributes)
        let textSize = text.size()
        let padding = CGSize(width: 32, height: 16)
        let bottomMargin = size.height * (format == .stories ? 0.14 : 0.05)
        let capsule = CGRect(
            x: (size.width - textSize.width) / 2 - padding.width,
            y: size.height - bottomMargin - textSize.height - padding.height * 2,
            width: textSize.width + padding.width * 2,
            height: textSize.height + padding.height * 2
        )
        UIColor.black.withAlphaComponent(0.45).setFill()
        UIBezierPath(roundedRect: capsule, cornerRadius: capsule.height / 2).fill()
        text.draw(at: CGPoint(x: capsule.minX + padding.width, y: capsule.minY + padding.height))
    }

    private static func aspectFill(_ size: CGSize, in rect: CGRect) -> CGRect {
        let scale = max(rect.width / size.width, rect.height / size.height)
        let scaled = CGSize(width: size.width * scale, height: size.height * scale)
        return CGRect(x: rect.midX - scaled.width / 2, y: rect.midY - scaled.height / 2,
                      width: scaled.width, height: scaled.height)
    }
}
