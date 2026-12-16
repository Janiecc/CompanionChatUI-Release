import SwiftUI
import UIKit

/// One wallpaper's actual stored artwork. Shared by Chat Info's 背景 tab and
/// Chat Settings so both routes always show the same library.
struct ChatWallpaperThumbnail: View {
    let wallpaper: ChatWallpaperID
    @ObservedObject var appearance: ChatAppearanceStore

    var body: some View {
        switch wallpaper {
        case .deepBlue, .lightBlue:
            Image(wallpaper.defaultScene.assetName).resizable().scaledToFill()
        case .nebula:
            Image("ChatWallpaperNebula").resizable().scaledToFill()
        case .imported:
            if let image = importedImage {
                Image(uiImage: image).resizable().scaledToFill()
            } else {
                Color(uiColor: .secondarySystemBackground)
            }
        }
    }

    private var importedImage: UIImage? {
        appearance.wallpaperURL(for: wallpaper).flatMap { ChatAppearanceImages.image(at: $0) }
    }
}

/// Loads source pixels for the native wallpaper crop view.
@MainActor enum ChatWallpaperCropSource {
    static func image(for wallpaper: ChatWallpaperID, appearance: ChatAppearanceStore) -> CGImage? {
        ChatAppearanceImages.artwork(for: wallpaper, in: appearance)?.image.cgImage
    }
}
