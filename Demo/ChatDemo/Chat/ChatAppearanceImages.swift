import ImageIO
import SwiftUI

struct ChatWallpaperArtwork {
    let id: ChatWallpaperID
    let image: UIImage

    func frame(in bounds: CGRect) -> CGRect {
        let scale = max(bounds.width / image.size.width, bounds.height / image.size.height)
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        return CGRect(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2,
                      width: size.width, height: size.height)
    }

}

extension EnvironmentValues {
    @Entry var chatWallpaperArtwork: ChatWallpaperArtwork?
    @Entry var chatWallpaperFrame: CGRect = .zero
}

@MainActor enum ChatAppearanceImages {
    private static let cache: NSCache<NSURL, UIImage> = {
        let cache = NSCache<NSURL, UIImage>()
        cache.totalCostLimit = 32 * 1024 * 1024
        return cache
    }()

    static func image(at url: URL) -> UIImage? {
        if let cached = cache.object(forKey: url as NSURL) { return cached }
        guard let image = UIImage(contentsOfFile: url.path), let cgImage = image.cgImage else { return nil }
        cache.setObject(image, forKey: url as NSURL, cost: cgImage.bytesPerRow * cgImage.height)
        return image
    }

    static func artwork(for id: ChatWallpaperID, in store: ChatAppearanceStore) -> ChatWallpaperArtwork? {
        let image: UIImage?
        switch id {
        case .deepBlue, .lightBlue: image = UIImage(named: id.defaultScene.assetName)
        case .nebula: image = UIImage(named: "ChatWallpaperNebula")
        case .imported: image = store.wallpaperURL(for: id).flatMap { Self.image(at: $0) }
        }
        return image.map { ChatWallpaperArtwork(id: id, image: $0) }
    }
}

/// The app stores a size-bounded, orientation-correct copy and discards photo metadata.
enum ChatPhotoImport {
    nonisolated static func image(from data: Data, maxDimension: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxDimension,
        ] as CFDictionary)
    }

    nonisolated static func jpeg(from source: CGImage, maxDimension: Int? = nil) -> Data? {
        let image: CGImage
        let longestSide = max(source.width, source.height)
        if let maxDimension, longestSide > maxDimension {
            let scale = CGFloat(maxDimension) / CGFloat(longestSide)
            let width = max(1, Int((CGFloat(source.width) * scale).rounded()))
            let height = max(1, Int((CGFloat(source.height) * scale).rounded()))
            guard let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                          bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(),
                                          bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
            else { return nil }
            context.interpolationQuality = .high
            context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
            guard let resized = context.makeImage() else { return nil }
            image = resized
        } else {
            image = source
        }
        guard let result = CFDataCreateMutable(kCFAllocatorDefault, 0),
              let destination = CGImageDestinationCreateWithData(result, "public.jpeg" as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, [
            kCGImageDestinationLossyCompressionQuality: 0.9,
        ] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? (result as Data) : nil
    }
}
