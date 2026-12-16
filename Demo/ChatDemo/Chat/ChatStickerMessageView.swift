import SwiftUI
import UIKit

/// A sent sticker in the transcript: WeChat-style adaptive sizing. Natural
/// display size is pixel size / 3; below the 120×120pt cap it stays natural,
/// above it the sticker scales down proportionally. Never upscaled, cropped or
/// stretched, never wrapped in a bubble or a fill.
struct ChatStickerMessageView: View {
    let sticker: ChatStickerMessage

    /// Maximum display range in points — a cap, not a fixed size.
    private static let maxDimension: CGFloat = 120
    /// Pixel → point: the default natural display size is the pixel size / 3.
    private static let pixelScale: CGFloat = 3

    var body: some View {
        Group {
            if let image = ChatStickerImages.image(sticker) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: displaySize.width, height: displaySize.height)
            } else {
                Color.clear
                    .frame(width: displaySize.width, height: displaySize.height)
            }
        }
        .accessibilityLabel("贴纸")
    }

    private var displaySize: CGSize {
        // Natural point size = pixel size / 3. Under the cap it stays natural,
        // over it the sticker scales down proportionally (alpha + ratio kept).
        let width = CGFloat(max(1, sticker.pixelWidth)) / Self.pixelScale
        let height = CGFloat(max(1, sticker.pixelHeight)) / Self.pixelScale
        let scale = min(1, Self.maxDimension / max(width, height))
        return CGSize(width: max(1, width * scale), height: max(1, height * scale))
    }
}

/// Small cached previews for sent stickers (the message keeps its own copy).
enum ChatStickerImages {
    private static let cache = NSCache<NSString, UIImage>()

    static func image(_ sticker: ChatStickerMessage) -> UIImage? {
        let key = sticker.id.uuidString as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let image = UIImage(contentsOfFile: sticker.imageURL.path) else { return nil }
        cache.countLimit = 64
        cache.setObject(image, forKey: key)
        return image
    }
}
