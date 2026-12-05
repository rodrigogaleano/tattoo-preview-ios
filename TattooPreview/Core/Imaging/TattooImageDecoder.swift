import CoreGraphics
import Foundation
import ImageIO

nonisolated enum TattooImageError: Error, Equatable {
    case unreadable
}

/// Decodifica a arte importada já reduzida: a tatuagem ocupa uma fração pequena
/// da textura de pele, então não vale manter a foto em resolução cheia na memória.
nonisolated enum TattooImageDecoder {
    static let maxPixelSize = 1024

    static func decode(_ data: Data, maxPixelSize: Int = maxPixelSize) throws -> CGImage {
        let sourceOptions = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let source = CGImageSourceCreateWithData(data as CFData, sourceOptions),
              CGImageSourceGetCount(source) > 0 else {
            throw TattooImageError.unreadable
        }

        let thumbnailOptions = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize
        ] as CFDictionary
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, thumbnailOptions) else {
            throw TattooImageError.unreadable
        }
        return image
    }
}
