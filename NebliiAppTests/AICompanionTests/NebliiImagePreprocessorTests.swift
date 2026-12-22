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
import XCTest

@testable import NebliiApp

final class NebliiImagePreprocessorTests: XCTestCase {
    func testTargetDimensionsPreservesAspectRatioAndHandlesEdges() {
        let landscape = NebliiImagePreprocessor.targetDimensions(originalWidth: 2400, originalHeight: 1200, maxDimension: 1024)
        XCTAssertEqual(landscape.width, 1024)
        XCTAssertEqual(landscape.height, 512)

        let portrait = NebliiImagePreprocessor.targetDimensions(originalWidth: 1200, originalHeight: 2400, maxDimension: 1024)
        XCTAssertEqual(portrait.width, 512)
        XCTAssertEqual(portrait.height, 1024)

        let square = NebliiImagePreprocessor.targetDimensions(originalWidth: 2048, originalHeight: 2048, maxDimension: 1024)
        XCTAssertEqual(square.width, 1024)
        XCTAssertEqual(square.height, 1024)

        let smaller = NebliiImagePreprocessor.targetDimensions(originalWidth: 800, originalHeight: 600, maxDimension: 1024)
        XCTAssertEqual(smaller.width, 800)
        XCTAssertEqual(smaller.height, 600)

        let extreme = NebliiImagePreprocessor.targetDimensions(originalWidth: 10_000, originalHeight: 1, maxDimension: 64)
        XCTAssertEqual(extreme.width, 64)
        XCTAssertEqual(extreme.height, 1)

        XCTAssertEqual(
            NebliiImagePreprocessor.targetDimensions(originalWidth: 0, originalHeight: 100, maxDimension: 1024).width,
            0
        )
        XCTAssertEqual(
            NebliiImagePreprocessor.targetDimensions(originalWidth: -50, originalHeight: 100, maxDimension: 1024).height,
            0
        )
        XCTAssertEqual(
            NebliiImagePreprocessor.targetDimensions(originalWidth: 100, originalHeight: 100, maxDimension: 0).width,
            0
        )
    }

    func testPreprocessingConfigClampsBoundsAndRejectsInvalidData() {
        XCTAssertEqual(NebliiImagePreprocessingConfig.defaultConfig.maxDimension, 1024)
        XCTAssertEqual(NebliiImagePreprocessingConfig.defaultConfig.jpegQuality, 0.82, accuracy: 0.0001)

        let clampedLow = NebliiImagePreprocessingConfig(maxDimension: 16, jpegQuality: -0.5)
        XCTAssertEqual(clampedLow.maxDimension, 64)
        XCTAssertEqual(clampedLow.jpegQuality, 0.1, accuracy: 0.0001)

        let clampedHigh = NebliiImagePreprocessingConfig(maxDimension: 2048, jpegQuality: 2.5)
        XCTAssertEqual(clampedHigh.maxDimension, 2048)
        XCTAssertEqual(clampedHigh.jpegQuality, 1.0, accuracy: 0.0001)

        let nanQuality = NebliiImagePreprocessingConfig(jpegQuality: .nan)
        XCTAssertEqual(nanQuality.jpegQuality, 0.82, accuracy: 0.0001)

        XCTAssertThrowsError(try NebliiImagePreprocessor.prepareImageData(Data())) {
            XCTAssertEqual($0 as? NebliiImagePreprocessorError, .emptyData)
        }
        XCTAssertThrowsError(try NebliiImagePreprocessor.prepareImageData(Data("not-an-image".utf8))) {
            XCTAssertEqual($0 as? NebliiImagePreprocessorError, .invalidImageData)
        }
    }

    #if canImport(CoreGraphics) && canImport(ImageIO) && canImport(UniformTypeIdentifiers)
    private func makePNGData(width: Int, height: Int) throws -> Data {
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let context = try XCTUnwrap(
            CGContext(
                data: nil,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: colorSpace,
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
        )
        context.setFillColor(red: 0.25, green: 0.55, blue: 0.85, alpha: 1.0)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let cgImage = try XCTUnwrap(context.makeImage())
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, cgImage, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    func testPrepareImageDataDownscalesLargePNGToJPEGWithoutUpscalingSmallImages() throws {
        let largePNG = try makePNGData(width: 2400, height: 1200)
        let processed = try NebliiImagePreprocessor.prepareImageData(largePNG)
        XCTAssertEqual(processed.width, 1024)
        XCTAssertEqual(processed.height, 512)
        XCTAssertEqual(processed.originalByteCount, largePNG.count)
        XCTAssertFalse(processed.data.isEmpty)

        let jpegSource = try XCTUnwrap(CGImageSourceCreateWithData(processed.data as CFData, nil))
        XCTAssertEqual(CGImageSourceGetType(jpegSource) as String?, UTType.jpeg.identifier)
        let decodedImage = try XCTUnwrap(CGImageSourceCreateImageAtIndex(jpegSource, 0, nil))
        XCTAssertEqual(decodedImage.width, 1024)
        XCTAssertEqual(decodedImage.height, 512)

        let smallPNG = try makePNGData(width: 400, height: 300)
        let processedSmall = try NebliiImagePreprocessor.prepareImageData(smallPNG)
        XCTAssertEqual(processedSmall.width, 400)
        XCTAssertEqual(processedSmall.height, 300)
    }
    #endif
}
