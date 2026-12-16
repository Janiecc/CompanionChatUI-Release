import SwiftUI
import UIKit
import ImageIO
import UniformTypeIdentifiers
import Combine

/// Library sticker. A stable id, a local image resource and optional metadata
/// used by the local sticker picker.
struct ChatSticker: Identifiable, Equatable, Sendable, Codable {
    let id: UUID
    let imageURL: URL
    let name: String?
    let semanticDescription: String?
    let tags: [String]
    let pixelWidth: Int
    let pixelHeight: Int
}

/// Persistent local sticker library (Application Support). Import preserves the
/// original aspect ratio and alpha channel; the grid thumbnail and the chat
/// display size are derived independently and never written back into the
/// original resource.
@MainActor
final class ChatStickerStore: ObservableObject {
    static let shared = ChatStickerStore()

    @Published private(set) var stickers: [ChatSticker] = []

    private let root: URL
    private let indexURL: URL
    private let cache = NSCache<NSString, UIImage>()

    private init() {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        root = base.appendingPathComponent("CompanionChatStickersLibrary", isDirectory: true)
        indexURL = root.appendingPathComponent("stickers.json")
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        load()
    }

    // MARK: Persistence

    private func load() {
        guard let data = try? Data(contentsOf: indexURL),
              let decoded = try? JSONDecoder().decode([ChatSticker].self, from: data) else { return }
        stickers = decoded.filter { FileManager.default.fileExists(atPath: $0.imageURL.path) }
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(stickers) else { return }
        try? data.write(to: indexURL, options: [.atomic])
    }

    // MARK: Import / delete

    @discardableResult
    func importSticker(_ data: Data) -> ChatSticker? {
        guard let dims = Self.dimensions(of: data) else { return nil }
        let id = UUID()
        let dir = root.appendingPathComponent(id.uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let original = dir.appendingPathComponent("original")
            let thumbnail = dir.appendingPathComponent("thumbnail.png")
            try data.write(to: original, options: [.atomic])
            guard let thumbData = Self.pngThumbnail(from: data, maxPixel: 400) else { throw CocoaError(.fileWriteUnknown) }
            try thumbData.write(to: thumbnail, options: [.atomic])
            let sticker = ChatSticker(id: id, imageURL: original, name: nil,
                                      semanticDescription: nil, tags: [],
                                      pixelWidth: dims.width, pixelHeight: dims.height)
            stickers.append(sticker)
            persist()
            return sticker
        } catch {
            try? FileManager.default.removeItem(at: dir)
            return nil
        }
    }

    func delete(_ sticker: ChatSticker) {
        stickers.removeAll { $0.id == sticker.id }
        try? FileManager.default.removeItem(at: sticker.imageURL.deletingLastPathComponent())
        cache.removeObject(forKey: sticker.id.uuidString as NSString)
        cache.removeObject(forKey: (sticker.id.uuidString + ".thumb") as NSString)
        persist()
    }

    // MARK: Images (cached)

    func image(for sticker: ChatSticker) -> UIImage? {
        image(at: sticker.imageURL, key: sticker.id.uuidString)
    }

    func thumbnail(for sticker: ChatSticker) -> UIImage? {
        let url = sticker.imageURL.deletingLastPathComponent().appendingPathComponent("thumbnail.png")
        return image(at: url, key: sticker.id.uuidString + ".thumb")
    }

    private func image(at url: URL, key: String) -> UIImage? {
        let nsKey = key as NSString
        if let cached = cache.object(forKey: nsKey) { return cached }
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: nsKey)
        return image
    }

    /// Copies a sticker's original bytes into a message-owned temporary file so
    /// deleting the library item never breaks an already-sent message.
    func messageCopy(of sticker: ChatSticker) -> ChatStickerMessage? {
        guard let data = try? Data(contentsOf: sticker.imageURL) else { return nil }
        let id = UUID()
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("CompanionChatStickerMessages", isDirectory: true)
            .appendingPathComponent(id.uuidString, isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let url = dir.appendingPathComponent("sticker")
            try data.write(to: url, options: [.atomic])
            return ChatStickerMessage(id: id, imageURL: url,
                                      pixelWidth: sticker.pixelWidth, pixelHeight: sticker.pixelHeight)
        } catch {
            try? FileManager.default.removeItem(at: dir)
            return nil
        }
    }

    // MARK: Image IO

    static func dimensions(of data: Data) -> (width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int, width > 0, height > 0 else { return nil }
        return (width, height)
    }

    static func pngThumbnail(from data: Data, maxPixel: Int) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixel,
                kCGImageSourceShouldCacheImmediately: true,
              ] as CFDictionary) else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil)
        else { return nil }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }
}

extension ChatSticker {
    static let demoSample: Self? = Bundle.main.url(forResource: "DemoSticker", withExtension: "png").map { url in
        Self(id: UUID(), imageURL: url, name: "示例贴纸", semanticDescription: nil, tags: [],
             pixelWidth: 160, pixelHeight: 160)
    }
}
