import CoreGraphics
import Foundation
import ImageIO

nonisolated struct ChatWallpaperBrightness: Codable, Equatable, Sendable {
    let scene: ChatWallpaperScene
    let viewportAspectRatio: CGFloat

    func matches(aspectRatio: CGFloat) -> Bool {
        abs(viewportAspectRatio - aspectRatio) <= 0.001
    }

    static func aspectRatio(of viewport: CGSize) -> CGFloat? {
        guard viewport.width > 0, viewport.height > 0 else { return nil }
        let ratio = viewport.width / viewport.height
        return ratio.isFinite && ratio > 0 ? ratio : nil
    }

    static func analyze(_ jpeg: Data, viewportAspectRatio: CGFloat) -> Self? {
        guard viewportAspectRatio.isFinite, viewportAspectRatio > 0,
              let source = CGImageSourceCreateWithData(jpeg as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }

        return analyze(image: image, viewportAspectRatio: viewportAspectRatio)
    }

    static func analyze(image: CGImage, viewportAspectRatio: CGFloat) -> Self? {
        guard viewportAspectRatio.isFinite, viewportAspectRatio > 0 else { return nil }
        let size = CGSize(width: image.width, height: image.height)
        let viewport = CGSize(width: viewportAspectRatio, height: 1)
        let crop = ChatPhotoCrop().sourceRect(image: size, viewport: viewport)
        let side = 48
        let scaleX = CGFloat(side) / crop.width
        let scaleY = CGFloat(side) / crop.height
        let sampleFrame = CGRect(x: -crop.minX * scaleX, y: (crop.maxY - size.height) * scaleY,
                                 width: size.width * scaleX, height: size.height * scaleY)
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let brightness: Double? = pixels.withUnsafeMutableBufferPointer { buffer in
            guard let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
                  let context = CGContext(data: buffer.baseAddress, width: side, height: side,
                                          bitsPerComponent: 8, bytesPerRow: side * 4, space: colorSpace,
                                          bitmapInfo: CGBitmapInfo.byteOrder32Big.rawValue |
                                            CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
            context.interpolationQuality = .high
            context.draw(image, in: sampleFrame)

            var sum = 0.0
            for offset in stride(from: 0, to: buffer.count, by: 4) {
                // Convert sRGB to linear luminance, then average perceptual lightness (CIE L*).
                let y = 0.2126 * linearRGB[Int(buffer[offset])]
                    + 0.7152 * linearRGB[Int(buffer[offset + 1])]
                    + 0.0722 * linearRGB[Int(buffer[offset + 2])]
                sum += y > 216.0 / 24389 ? 116 * pow(y, 1.0 / 3) - 16 : y * (24389.0 / 27)
            }
            return sum / Double(side * side)
        }
        guard let brightness else { return nil }
        return Self(scene: brightness >= 50 ? .lightBlue : .deepBlue,
                    viewportAspectRatio: viewportAspectRatio)
    }

    private static let linearRGB: [Double] = (0...255).map { byte in
        let value = Double(byte) / 255
        return value <= 0.04045 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }
}
