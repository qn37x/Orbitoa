#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
#if canImport(ImageIO)
import ImageIO
#endif
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

/// Configuration controlling maximum edge size and JPEG compression quality for Neblii vision inputs.
public struct NebliiImagePreprocessingConfig: Equatable, Sendable {
    public let maxDimension: Int
    public let jpegQuality: Double

    public static let defaultConfig = NebliiImagePreprocessingConfig()

    public init(maxDimension: Int = 1024, jpegQuality: Double = 0.82) {
        self.maxDimension = max(64, maxDimension)
        let safeQuality = jpegQuality.isNaN ? 0.82 : jpegQuality
        self.jpegQuality = min(1.0, max(0.1, safeQuality))
    }
}

/// Downscaled, EXIF-normalized JPEG image payload ready for multimodal inference.
public struct NebliiProcessedImage: Equatable, Sendable {
    public let data: Data
    public let width: Int
    public let height: Int
    public let originalByteCount: Int

    public init(data: Data, width: Int, height: Int, originalByteCount: Int) {
        self.data = data
        self.width = width
        self.height = height
        self.originalByteCount = originalByteCount
    }
}

/// Typed failures emitted by `NebliiImagePreprocessor`.
public enum NebliiImagePreprocessorError: Error, LocalizedError, Equatable, Sendable {
    case emptyData
    case invalidImageData
    case encodingFailed

    public var errorDescription: String? {
        switch self {
        case .emptyData:
            return "Image payload is empty."
        case .invalidImageData:
            return "Unable to decode the provided image data."
        case .encodingFailed:
            return "Unable to encode the downscaled image as JPEG."
        }
    }
}

/// Thread-safe, UIKit-free ImageIO downscaler and JPEG encoder for multimodal image inputs.
public enum NebliiImagePreprocessor: Sendable {
    /// Computes aspect-ratio-preserving target dimensions capped at `maxDimension` without upscaling.
    public static func targetDimensions(
        originalWidth: Int,
        originalHeight: Int,
        maxDimension: Int
    ) -> (width: Int, height: Int) {
        guard originalWidth > 0, originalHeight > 0, maxDimension > 0 else {
            return (0, 0)
        }

        let longestEdge = max(originalWidth, originalHeight)
        if longestEdge <= maxDimension {
            return (originalWidth, originalHeight)
        }

        let scale = Double(maxDimension) / Double(longestEdge)
        if originalWidth >= originalHeight {
            let scaledHeight = max(1, Int((Double(originalHeight) * scale).rounded()))
            return (maxDimension, scaledHeight)
        }
        let scaledWidth = max(1, Int((Double(originalWidth) * scale).rounded()))
        return (scaledWidth, maxDimension)
    }

    /// Decodes raw image bytes off the main thread, applies orientation transforms, downscales, and encodes JPEG.
    public static func prepareImageData(
        _ rawData: Data,
        config: NebliiImagePreprocessingConfig = .defaultConfig
    ) throws -> NebliiProcessedImage {
        guard !rawData.isEmpty else {
            throw NebliiImagePreprocessorError.emptyData
        }

        #if canImport(ImageIO) && canImport(CoreGraphics) && canImport(UniformTypeIdentifiers)
        let sourceOptions: [CFString: Any] = [
            kCGImageSourceShouldCache: false
        ]
        guard let imageSource = CGImageSourceCreateWithData(rawData as CFData, sourceOptions as CFDictionary),
              CGImageSourceGetCount(imageSource) > 0 else {
            throw NebliiImagePreprocessorError.invalidImageData
        }

        let thumbnailOptions: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: config.maxDimension
        ]
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(
            imageSource,
            0,
            thumbnailOptions as CFDictionary
        ) else {
            throw NebliiImagePreprocessorError.invalidImageData
        }

        let outputData = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(
            outputData,
            UTType.jpeg.identifier as CFString,
            1,
            nil
        ) else {
            throw NebliiImagePreprocessorError.encodingFailed
        }

        let destinationOptions: [CFString: Any] = [
            kCGImageDestinationLossyCompressionQuality: config.jpegQuality
        ]
        CGImageDestinationAddImage(destination, thumbnail, destinationOptions as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw NebliiImagePreprocessorError.encodingFailed
        }

        let encodedData = outputData as Data
        guard !encodedData.isEmpty else {
            throw NebliiImagePreprocessorError.encodingFailed
        }

        return NebliiProcessedImage(
            data: encodedData,
            width: thumbnail.width,
            height: thumbnail.height,
            originalByteCount: rawData.count
        )
        #else
        throw NebliiImagePreprocessorError.invalidImageData
        #endif
    }
}
