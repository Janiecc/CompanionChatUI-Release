import UIKit
import ImageIO

struct ChatPhotoViewerRequest: Identifiable {
    let id = UUID()
    let photos: [ChatPhotoAttachment]
    let index: Int
}

enum ChatPhotoImages {
    private static let cache = NSCache<NSString, UIImage>()
    static func thumbnail(_ photo: ChatPhotoAttachment) -> UIImage {
        let key = photo.id.uuidString as NSString
        if let cached = cache.object(forKey: key) { return cached }
        let result: UIImage
        switch photo.source {
        case .local(_, let url): result = UIImage(contentsOfFile: url.path) ?? UIImage()
        case .synthetic(let seed): result = synthetic(seed, size: CGSize(width: photo.pixelWidth, height: photo.pixelHeight))
        }
        cache.countLimit = 64
        cache.setObject(result, forKey: key)
        return result
    }

    nonisolated static func original(_ photo: ChatPhotoAttachment) -> CGImage? {
        guard case .local(let url, _) = photo.source,
              let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 4096,
            kCGImageSourceShouldCacheImmediately: true,
        ] as CFDictionary)
    }

    private static func synthetic(_ seed: Int, size: CGSize) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let colors: [UIColor] = [.systemIndigo, .systemTeal, .systemOrange, .systemPink]
            colors[Int(seed.magnitude % UInt(colors.count))].setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor.white.withAlphaComponent(0.3).setFill()
            context.cgContext.fillEllipse(in: CGRect(x: size.width * 0.2, y: size.height * 0.16,
                                                     width: size.width * 0.7, height: size.width * 0.7))
            UIColor.white.withAlphaComponent(0.6).setFill()
            context.fill(CGRect(x: 0, y: size.height * 0.7, width: size.width, height: size.height * 0.3))
            let title = "DEMO\nPHOTO \(seed + 1)"
            (title as NSString).draw(at: CGPoint(x: 48, y: size.height * 0.78), withAttributes: [
                .font: UIFont.systemFont(ofSize: 40, weight: .semibold), .foregroundColor: UIColor.black,
            ])
        }
    }
}

extension ChatPhotoAttachment {
    static let demoSample = Self(id: UUID(), source: .synthetic(0), pixelWidth: 400, pixelHeight: 300)
}
