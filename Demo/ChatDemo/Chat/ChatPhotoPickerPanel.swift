import SwiftUI
import PhotosUI
import ImageIO
import UniformTypeIdentifiers
import Combine

/// Shared provider loading for BOTH the half-screen inline grid and the full
/// system picker. The ordered loop, validation and store live in the model's
/// single `send` path, so neither entry can double-send or diverge.
nonisolated enum ChatPhotoImporter {
    static func data(from provider: NSItemProvider) async throws -> Data {
        guard let type = provider.registeredTypeIdentifiers.first(where: {
            UTType($0)?.conforms(to: .image) == true
        }) else { throw ChatPhotoFiles.ImportError.unreadable }
        return try await withCheckedThrowingContinuation { continuation in
            provider.loadDataRepresentation(forTypeIdentifier: type) { data, error in
                if let error { continuation.resume(throwing: error) }
                else if let data { continuation.resume(returning: data) }
                else { continuation.resume(throwing: ChatPhotoFiles.ImportError.unreadable) }
            }
        }
    }
}

/// One shared selection/import gate for the whole `.photos` surface. The
/// inline grid's Send button and the full picker's native completion both call
/// `send`, so the ordered selection is imported and delivered exactly once.
@MainActor
final class ChatPhotoPickerModel: ObservableObject {
    @Published private(set) var selection: [PHPickerResult] = []
    @Published private(set) var isImporting = false
    @Published private(set) var error: String? = nil

    var onSend: (([ChatPhotoAttachment]) -> Void)?
    var onCancel: (() -> Void)?

    private(set) var active = false
    private var gate = ChatPhotoImportGate()
    private var importTask: Task<Void, Never>?

    func setActive(_ active: Bool) {
        guard self.active != active else { return }
        self.active = active
        if !active { cancelImport() }
    }

    /// Continuous selection only updates state (including deselect-all); it
    /// never imports files or sends a message by itself.
    func updateSelection(_ results: [PHPickerResult]) {
        if active { selection = results }
    }

    func send() {
        send(selection)
    }

    func send(_ results: [PHPickerResult]) {
        guard active, !results.isEmpty, importTask == nil else { return }
        guard let token = gate.begin(selectionCount: results.count) else { return }
        error = nil
        isImporting = true
        importTask = Task { @MainActor in
            var imported: [ChatPhotoAttachment] = []
            do {
                for result in results {
                    try Task.checkCancellation()
                    let data = try await ChatPhotoImporter.data(from: result.itemProvider)
                    try Task.checkCancellation()
                    let photo = try await Task.detached(priority: .userInitiated) {
                        try ChatPhotoFiles.store(data)
                    }.value
                    imported.append(photo)
                }
                try Task.checkCancellation()
                guard gate.finish(token) else { ChatPhotoFiles.remove(imported); return }
                selection = []
                importTask = nil
                isImporting = false
                onSend?(imported)
            } catch {
                ChatPhotoFiles.remove(imported)
                if gate.finish(token), !Task.isCancelled {
                    importTask = nil
                    isImporting = false
                    self.error = "图片加载失败，未发送。请再次确认或重新选择。"
                }
            }
        }
    }

    func cancelImport() {
        importTask?.cancel()
        importTask = nil
        gate.cancel()
        selection = []
        isImporting = false
        error = nil
    }
}

/// Half-screen bottom sheet: the native inline grid fills the whole panel,
/// with a single Liquid Glass capsule floating over the bottom-right corner.
/// Empty → "所有照片" opens the full system picker; selected → the SAME button
/// becomes a blue "发送 N 张照片" that sends directly.
struct ChatPhotoPickerPanel: View {
    @ObservedObject var model: ChatPhotoPickerModel
    let bottomInset: CGFloat
    let onShowAllPhotos: () -> Void

    var body: some View {
        ChatNativeInlinePhotosPicker { results in
            model.updateSelection(results)
        }
        .background(Color(uiColor: .systemBackground))
        .overlay(alignment: .bottomTrailing) {
            quickActionButton
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let error = model.error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(10)
                    .frame(maxWidth: .infinity)
                    .background(.regularMaterial)
            }
        }
    }

    /// The quick action switches between selection and sending.
    private var quickActionButton: some View {
        let selected = !model.selection.isEmpty
        return Button {
            if selected { model.send() } else { onShowAllPhotos() }
        } label: {
            HStack(spacing: 6) {
                if !selected {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 14, weight: .semibold))
                }
                Text(selected ? "发送 \(model.selection.count) 张照片" : "所有照片")
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(selected ? Color.white : Color.primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .glassEffect(quickActionGlass, in: .capsule)
        }
        .buttonStyle(.plain)
        .disabled(model.isImporting)
        .padding(.trailing, 16)
        .padding(.bottom, max(0, bottomInset) + 10)
        .accessibilityLabel(selected ? "发送 \(model.selection.count) 张照片" : "所有照片")
        .accessibilityIdentifier("chat.photos.quickAction")
    }

    private var quickActionGlass: Glass {
        (model.selection.isEmpty ? Glass.regular : Glass.regular.tint(.blue)).interactive()
    }
}

private struct ChatNativeInlinePhotosPicker: UIViewControllerRepresentable {
    let onSelection: ([PHPickerResult]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onSelection: onSelection) }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        // No PHPhotoLibrary access, identifiers or whole-library authorization.
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 20
        configuration.selection = .continuousAndOrdered
        configuration.preferredAssetRepresentationMode = .current
        configuration.mode = .default
        // Fixed half-screen quick grid: hide the system nav bar, album tabs
        // and bottom toolbar so only the grid remains.
        configuration.edgesWithoutContentMargins = .all
        // Continuous selection has no distinguishable native completion on the
        // public SDK; a single app-level Send button confirms, while every
        // other native capability is preserved.
        configuration.disabledCapabilities = .selectionActions
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ picker: PHPickerViewController, context: Context) {
        context.coordinator.onSelection = onSelection
    }

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        var onSelection: ([PHPickerResult]) -> Void
        init(onSelection: @escaping ([PHPickerResult]) -> Void) {
            self.onSelection = onSelection
        }
        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            onSelection(results)
        }
    }
}

/// Atomic per-image local import. A group is published only after every file is ready.
nonisolated enum ChatPhotoFiles {
    enum ImportError: Error { case unreadable }

    static func store(_ data: Data) throws -> ChatPhotoAttachment {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0,
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: 900,
                kCGImageSourceShouldCacheImmediately: true,
              ] as CFDictionary) else { throw ImportError.unreadable }
        let id = UUID()
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CompanionChatPhotos", isDirectory: true)
            .appendingPathComponent(id.uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            let original = directory.appendingPathComponent("original")
            let preview = directory.appendingPathComponent("thumbnail.jpg")
            try data.write(to: original, options: [.atomic, .completeFileProtection])
            guard let destination = CGImageDestinationCreateWithURL(preview as CFURL, UTType.jpeg.identifier as CFString, 1, nil)
            else { throw ImportError.unreadable }
            CGImageDestinationAddImage(destination, thumbnail, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
            guard CGImageDestinationFinalize(destination) else { throw ImportError.unreadable }
            let orientation = properties[kCGImagePropertyOrientation] as? Int ?? 1
            let rotated = (5...8).contains(orientation)
            return ChatPhotoAttachment(id: id, source: .local(original: original, thumbnail: preview),
                pixelWidth: rotated ? height : width, pixelHeight: rotated ? width : height)
        } catch {
            try? FileManager.default.removeItem(at: directory)
            throw error
        }
    }

    static func remove(_ photos: [ChatPhotoAttachment]) {
        for photo in photos {
            if case .local(let url, _) = photo.source {
                try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
            }
        }
    }
}
