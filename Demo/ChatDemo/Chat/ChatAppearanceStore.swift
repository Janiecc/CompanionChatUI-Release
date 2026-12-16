import Combine
import CoreGraphics
import Foundation

enum ChatIncomingMaterial: String, CaseIterable, Codable, Equatable, Identifiable {
    case customOptics
    /// Native `.ultraThinMaterial` (iMessage-style translucent).
    case nativeUltraThin
    /// Native clear Liquid Glass: `.glassEffect(.clear, in: shape)`,
    /// high transparency, no extra fills or materials.
    case clearLiquidGlass
    /// Native tinted clear Liquid Glass:
    /// `.glassEffect(.clear.tint(color), in: shape)`.
    case tintedClearGlass

    var id: Self { self }

    /// Production label. No experiment letters or baseline wording.
    var title: String {
        switch self {
        case .customOptics: "Custom"
        case .nativeUltraThin: "Regular"
        case .clearLiquidGlass: "Clear"
        case .tintedClearGlass: "Clear tint"
        }
    }

    /// Only the tinted clear glass consumes the shared black/white tint.
    var usesDepthTint: Bool { self == .tintedClearGlass }
}

/// Send-adhesion glass material groups. Both glasses inside the send container
/// (plus button + composer) switch TOGETHER, so the container never mixes
/// variants mid-experiment. D is the confirmed final default (Issue #102):
/// `.clear.tint(tintColor)` with `.interactive()` appended at the call sites.
enum ChatSendGlassMode: String, CaseIterable, Codable, Equatable, Identifiable {
    /// A (baseline): the original Regular material everywhere.
    case aRegularBaseline
    /// B (clear): Clear material everywhere, no tint.
    case bClear
    /// C (tinted): Regular + Tint everywhere, with the SAME tint color and
    /// opacity (the shared depth tint used across the window).
    case cRegularTint
    /// D (final default): Clear + Tint everywhere — the accepted final
    /// composer/plus material, reusing the shared depth tint.
    case dClearTint

    var id: Self { self }

    /// Production label. Experiment letters/baseline wording never surface.
    var title: String {
        switch self {
        case .aRegularBaseline: "Regular"
        case .bClear: "Clear"
        case .cRegularTint: "Regular tint"
        case .dClearTint: "Clear tint"
        }
    }

    /// Regular + Tint and Clear + Tint consume the shared depth tint.
    var usesDepthTint: Bool { self == .cRegularTint || self == .dClearTint }
}

/// Shared Chat glass depth: 深色 uses the black tint, 浅色 uses the white tint.
/// The choice is independent from the global app color scheme. When no explicit
/// choice has been saved, the tint follows the wallpaper scene exactly as it
/// did before this setting existed.
enum ChatGlassDepth: String, CaseIterable, Codable, Equatable, Identifiable {
    case dark
    case light

    var id: Self { self }

    var title: String {
        switch self {
        case .dark: "深色"
        case .light: "浅色"
        }
    }

    var tintIsBlack: Bool { self == .dark }
}

enum ChatWallpaperID: Hashable, Codable, Identifiable {
    case deepBlue, nebula, lightBlue
    case imported(UUID)

    static let builtIn: [Self] = [.deepBlue, .nebula, .lightBlue]

    init(scene: ChatWallpaperScene) { self = scene == .deepBlue ? .deepBlue : .lightBlue }

    var id: Self { self }

    var defaultScene: ChatWallpaperScene {
        switch self {
        case .deepBlue: .deepBlue
        case .lightBlue, .nebula: .lightBlue
        case .imported: .deepBlue // Fallback while no analyzed sample is available.
        }
    }

    var importID: UUID? {
        if case let .imported(id) = self { return id }
        return nil
    }

    var title: String {
        switch self {
        case .deepBlue: "深蓝抽象"
        case .nebula: "粉色星云"
        case .lightBlue: "浅蓝抽象"
        case .imported: "自定义背景"
        }
    }
}

enum ChatWallpaperAppearanceMode: String, Codable, CaseIterable {
    case automatic, light, dark

    var title: String {
        switch self {
        case .automatic: "自动"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var scene: ChatWallpaperScene? {
        switch self {
        case .automatic: nil
        case .light: .lightBlue
        case .dark: .deepBlue
        }
    }
}

/// Which participant a stored chat avatar belongs to. assistant and viewer keep
/// independent avatar files and settings — setting or resetting one never
/// touches the other.
enum ChatAvatarOwner: String, Codable, CaseIterable {
    case assistant
    case viewer
}

/// Chat wallpapers have been shared across windows since the original debug selector.
/// Keep that scope for the saved appearance, independently of per-session model choices.
final class ChatAppearanceStore: ObservableObject {
    private struct Settings: Codable {
        var selection: ChatWallpaperID?
        var wallpapers: [UUID] = []
        /// Legacy single-avatar field (pre assistant/viewer split). Migrated to
        /// `assistantAvatar` on load, then cleared so it can never resurrect.
        var avatar: UUID?
        var assistantAvatar: UUID?
        var viewerAvatar: UUID?
        var wallpaperAppearances: [UUID: WallpaperAppearance]?
        var builtInAppearanceModes: [String: ChatWallpaperAppearanceMode]?
        /// Chat glass appearance. Stored as raw strings so an unknown future
        /// value can never fail the whole appearance file decode.
        var incomingMaterialMode: String?
        var sendGlassMode: String?
        /// Legacy PR #219 global depth override. Read once on load and folded
        /// into the current wallpaper's existing appearance mode; never used as
        /// an ongoing second source of truth.
        var glassDepth: String?
        var lightTint: Double?
        var darkTint: Double?
    }

    private struct WallpaperAppearance: Codable {
        var automatic: [ChatWallpaperBrightness] = []
        var mode: ChatWallpaperAppearanceMode = .automatic

        func brightness(for aspectRatio: CGFloat) -> ChatWallpaperBrightness? {
            automatic.last { $0.matches(aspectRatio: aspectRatio) }
        }
    }

    @Published private var settings: Settings
    private let directory: URL

    static let shared = ChatAppearanceStore(directory: URL.applicationSupportDirectory
        .appending(path: "ChatAppearance", directoryHint: .isDirectory))

    init(directory: URL) {
        self.directory = directory
        let storeURL = directory.appending(path: "appearance.json")
        var restored = (try? JSONDecoder().decode(Settings.self, from: Data(contentsOf: storeURL))) ?? Settings()
        restored.wallpapers.removeAll { !FileManager.default.fileExists(atPath: Self.imageURL($0, in: directory).path) }
        restored.wallpaperAppearances = restored.wallpaperAppearances?.filter { restored.wallpapers.contains($0.key) }
        if case let .imported(id) = restored.selection, !restored.wallpapers.contains(id) {
            restored.selection = nil
        }
        // Migrate the legacy single-avatar field to the assistant slot, then clear
        // it so an old JSON can never overwrite newer per-owner state.
        if restored.assistantAvatar == nil, let legacy = restored.avatar {
            restored.assistantAvatar = legacy
        }
        restored.avatar = nil
        if let id = restored.assistantAvatar,
           !FileManager.default.fileExists(atPath: Self.imageURL(id, in: directory).path) {
            restored.assistantAvatar = nil
        }
        if let id = restored.viewerAvatar,
           !FileManager.default.fileExists(atPath: Self.imageURL(id, in: directory).path) {
            restored.viewerAvatar = nil
        }
        // One-time migration of the short-lived PR #219 global depth override:
        // fold it into the current wallpaper's existing appearance mode and
        // remove it. From then on Settings and Finder share one state.
        var migratedLegacyDepth = false
        if let legacy = restored.glassDepth {
            if let depth = ChatGlassDepth(rawValue: legacy) {
                let target = restored.selection ?? ChatWallpaperID(scene: ChatWallpaperScene.mockDefault)
                let mode: ChatWallpaperAppearanceMode = depth == .dark ? .dark : .light
                if let id = target.importID, restored.wallpapers.contains(id) {
                    var appearances = restored.wallpaperAppearances ?? [:]
                    var appearance = appearances[id] ?? WallpaperAppearance()
                    appearance.mode = mode
                    appearances[id] = appearance
                    restored.wallpaperAppearances = appearances
                } else {
                    var modes = restored.builtInAppearanceModes ?? [:]
                    modes[target.title] = mode
                    restored.builtInAppearanceModes = modes
                }
            }
            restored.glassDepth = nil
            migratedLegacyDepth = true
        }
        if migratedLegacyDepth {
            try? JSONEncoder().encode(restored).write(to: storeURL, options: .atomic)
        }
        settings = restored
    }

    var selection: ChatWallpaperID? { settings.selection }
    var wallpapers: [ChatWallpaperID] { ChatWallpaperID.builtIn + settings.wallpapers.map(ChatWallpaperID.imported) }

    // MARK: Shared Chat glass appearance (Chat Settings)
    //
    // These values are persisted in the same appearance.json as wallpaper and
    // avatar state. Defaults preserve every installed-user choice: Incoming
    // Clear + Tint 30%, Composer Clear + Tint (D).
    //
    // The 深浅 choice is NOT a global override. It is the current wallpaper's
    // existing appearance mode (light/dark), so Settings and Wallpaper Finder
    // edit the exact same state. Automatic mode keeps its brightness-derived
    // scene and is resolved through `effectiveGlassDepth(for:)`.

    var incomingMaterial: ChatIncomingMaterial {
        settings.incomingMaterialMode.flatMap(ChatIncomingMaterial.init(rawValue:)) ?? .tintedClearGlass
    }

    var sendGlassMode: ChatSendGlassMode {
        settings.sendGlassMode.flatMap(ChatSendGlassMode.init(rawValue:)) ?? .dClearTint
    }

    /// The current effective tint depth for a resolved scene. This is the
    /// single tint mapping used by every real Chat glass surface and preview.
    func effectiveGlassDepth(for scene: ChatWallpaperScene) -> ChatGlassDepth {
        scene == .deepBlue ? .dark : .light
    }

    var lightTint: Double { clampedTint(settings.lightTint ?? 0.3) }
    var darkTint: Double { clampedTint(settings.darkTint ?? 0.3) }

    func tint(for depth: ChatGlassDepth) -> Double {
        depth == .dark ? darkTint : lightTint
    }

    func setIncomingMaterial(_ material: ChatIncomingMaterial) throws {
        guard incomingMaterial != material else { return }
        var updated = settings
        updated.incomingMaterialMode = material.rawValue
        try save(updated)
    }

    func setSendGlassMode(_ mode: ChatSendGlassMode) throws {
        guard sendGlassMode != mode else { return }
        var updated = settings
        updated.sendGlassMode = mode.rawValue
        try save(updated)
    }

    /// Settings' 深浅 row writes the same per-wallpaper appearance mode the
    /// Wallpaper Finder already edits. No separate override exists.
    func setGlassDepth(_ depth: ChatGlassDepth, for wallpaper: ChatWallpaperID) throws {
        try setAppearanceMode(depth == .dark ? .dark : .light, for: wallpaper)
    }

    /// The single Tint slider edits only the intensity of the selected depth.
    /// The other depth's saved intensity is left intact (pre-existing semantics:
    /// light and dark tint have always been independent values).
    func setTint(_ value: Double, for depth: ChatGlassDepth) throws {
        let value = clampedTint(value)
        guard abs(tint(for: depth) - value) > 0.0001 else { return }
        var updated = settings
        if depth == .dark { updated.darkTint = value } else { updated.lightTint = value }
        try save(updated)
    }

    private func clampedTint(_ value: Double) -> Double {
        min(0.5, max(0, value))
    }

    /// assistant avatar — kept for existing call sites.
    var avatarURL: URL? { avatarURL(for: .assistant) }

    /// The owner's custom avatar file, if one is stored. nil means "use the
    /// default asset"; it is never a fabricated path.
    func avatarURL(for owner: ChatAvatarOwner) -> URL? {
        let id: UUID?
        switch owner {
        case .assistant: id = settings.assistantAvatar
        case .viewer: id = settings.viewerAvatar
        }
        return id.map { Self.imageURL($0, in: directory) }
    }

    func wallpaperURL(for id: ChatWallpaperID) -> URL? {
        guard case let .imported(id) = id, settings.wallpapers.contains(id) else { return nil }
        return Self.imageURL(id, in: directory)
    }

    func scene(for wallpaper: ChatWallpaperID, viewportAspectRatio: CGFloat? = nil) -> ChatWallpaperScene {
        guard let id = wallpaper.importID, let appearance = settings.wallpaperAppearances?[id]
        else { return settings.builtInAppearanceModes?[wallpaper.title]?.scene ?? wallpaper.defaultScene }
        let measured = viewportAspectRatio.flatMap { appearance.brightness(for: $0) }
        return appearance.mode.scene ?? measured?.scene ?? appearance.automatic.last?.scene ?? wallpaper.defaultScene
    }

    func appearanceMode(for wallpaper: ChatWallpaperID) -> ChatWallpaperAppearanceMode {
        wallpaper.importID.flatMap { settings.wallpaperAppearances?[$0]?.mode }
            ?? settings.builtInAppearanceModes?[wallpaper.title] ?? .automatic
    }

    func needsWallpaperAnalysis(for wallpaper: ChatWallpaperID, viewportAspectRatio: CGFloat) -> Bool {
        guard let id = wallpaper.importID else { return false }
        return settings.wallpaperAppearances?[id]?.brightness(for: viewportAspectRatio) == nil
    }

    func recordWallpaperBrightness(_ brightness: ChatWallpaperBrightness, for wallpaper: ChatWallpaperID) throws {
        guard let id = wallpaper.importID, settings.wallpapers.contains(id) else { return }
        var appearance = settings.wallpaperAppearances?[id] ?? WallpaperAppearance()
        guard appearance.brightness(for: brightness.viewportAspectRatio) != brightness else { return }
        appearance.automatic.removeAll { $0.matches(aspectRatio: brightness.viewportAspectRatio) }
        appearance.automatic.append(brightness)
        // Bound stored samples for continuously resized windows.
        appearance.automatic = Array(appearance.automatic.suffix(8))
        try saveWallpaperAppearance(appearance, id: id)
    }

    func setAppearanceMode(_ mode: ChatWallpaperAppearanceMode, for wallpaper: ChatWallpaperID) throws {
        if let id = wallpaper.importID {
            guard settings.wallpapers.contains(id) else { return }
            var appearance = settings.wallpaperAppearances?[id] ?? WallpaperAppearance()
            guard appearance.mode != mode else { return }
            appearance.mode = mode
            try saveWallpaperAppearance(appearance, id: id)
        } else {
            guard wallpapers.contains(wallpaper) else { return }
            let title = wallpaper.title
            guard (settings.builtInAppearanceModes?[title] ?? .automatic) != mode else { return }
            var updated = settings
            var modes = updated.builtInAppearanceModes ?? [:]
            if mode == .automatic {
                modes.removeValue(forKey: title)
            } else {
                modes[title] = mode
            }
            updated.builtInAppearanceModes = modes
            try save(updated)
        }
    }

    private func saveWallpaperAppearance(_ appearance: WallpaperAppearance, id: UUID) throws {
        var updated = settings
        var appearances = updated.wallpaperAppearances ?? [:]
        appearances[id] = appearance
        updated.wallpaperAppearances = appearances
        try save(updated)
    }

    func select(_ id: ChatWallpaperID) throws {
        guard wallpapers.contains(id), selection != id else { return }
        var updated = settings
        updated.selection = id
        try save(updated)
    }

    @discardableResult
    func addWallpaper(_ data: Data, brightness: ChatWallpaperBrightness? = nil) throws -> ChatWallpaperID {
        let id = UUID()
        let wallpaper = ChatWallpaperID.imported(id)
        var updated = settings
        updated.wallpapers.append(id)
        updated.selection = wallpaper
        if let brightness {
            var appearances = updated.wallpaperAppearances ?? [:]
            appearances[id] = WallpaperAppearance(automatic: [brightness])
            updated.wallpaperAppearances = appearances
        }
        try saveImage(data, id: id, settings: updated)
        return wallpaper
    }

    /// Commit the crop, scene choice and active wallpaper together.
    func applyWallpaper(_ data: Data, brightness: ChatWallpaperBrightness,
                        mode: ChatWallpaperAppearanceMode, replacing existing: ChatWallpaperID?,
                        cropChanged: Bool) throws {
        if let existing, !cropChanged {
            if let id = existing.importID, settings.wallpapers.contains(id) {
                // Unchanged crop keeps the original UUID and image file. Only
                // the selection and the appearance mode change; the stored
                // brightness samples stay untouched.
                var updated = settings
                var appearances = updated.wallpaperAppearances ?? [:]
                var appearance = appearances[id] ?? WallpaperAppearance()
                appearance.mode = mode
                appearances[id] = appearance
                updated.wallpaperAppearances = appearances
                updated.selection = existing
                try save(updated)
                return
            }
            if existing.importID == nil {
                var updated = settings
                var modes = updated.builtInAppearanceModes ?? [:]
                modes[existing.title] = mode
                updated.builtInAppearanceModes = modes
                updated.selection = existing
                try save(updated)
                return
            }
        }
        let id = UUID()
        var updated = settings
        var appearances = updated.wallpaperAppearances ?? [:]
        if let oldID = existing?.importID,
           let index = updated.wallpapers.firstIndex(of: oldID) {
            updated.wallpapers[index] = id
            appearances.removeValue(forKey: oldID)
        } else {
            updated.wallpapers.append(id)
        }
        appearances[id] = WallpaperAppearance(automatic: [brightness], mode: mode)
        updated.wallpaperAppearances = appearances
        updated.selection = .imported(id)
        let previousURL = existing.flatMap { wallpaperURL(for: $0) }
        try saveImage(data, id: id, settings: updated)
        if let previousURL { try? FileManager.default.removeItem(at: previousURL) }
    }

    func removeWallpapers(_ wallpapers: Set<ChatWallpaperID>) throws {
        let removedIDs = Set(wallpapers.compactMap(\.importID)).intersection(settings.wallpapers)
        guard !removedIDs.isEmpty else { return }
        var updated = settings
        updated.wallpapers.removeAll { removedIDs.contains($0) }
        updated.wallpaperAppearances = updated.wallpaperAppearances?.filter { !removedIDs.contains($0.key) }
        if let currentID = updated.selection?.importID, removedIDs.contains(currentID) {
            updated.selection = nil
        }
        try save(updated)
        for id in removedIDs { try? FileManager.default.removeItem(at: Self.imageURL(id, in: directory)) }
    }

    /// Replaces the owner's custom avatar with `data`. The previous custom
    /// file (if any) is removed after the new one is saved; assistant and viewer
    /// use independent file identifiers and settings.
    @discardableResult
    func setAvatar(_ data: Data, for owner: ChatAvatarOwner) throws -> UUID {
        let previous = avatarURL(for: owner)
        let id = UUID()
        var updated = settings
        switch owner {
        case .assistant: updated.assistantAvatar = id
        case .viewer: updated.viewerAvatar = id
        }
        try saveImage(data, id: id, settings: updated)
        if let previous { try? FileManager.default.removeItem(at: previous) }
        return id
    }

    /// assistant avatar — kept for existing call sites.
    func setAvatar(_ data: Data) throws {
        try setAvatar(data, for: .assistant)
    }

    /// Removes the owner's custom avatar, falling back to the default asset.
    /// Only the owner's file and setting are touched.
    func resetAvatar(for owner: ChatAvatarOwner) throws {
        guard let previous = avatarURL(for: owner) else { return }
        var updated = settings
        switch owner {
        case .assistant: updated.assistantAvatar = nil
        case .viewer: updated.viewerAvatar = nil
        }
        try save(updated)
        try? FileManager.default.removeItem(at: previous)
    }

    private static func imageURL(_ id: UUID, in directory: URL) -> URL {
        directory.appending(path: "\(id.uuidString).jpg")
    }

    private func prepareDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    private func save(_ updated: Settings) throws {
        try prepareDirectory()
        try JSONEncoder().encode(updated).write(to: directory.appending(path: "appearance.json"), options: .atomic)
        settings = updated
    }

    private func saveImage(_ data: Data, id: UUID, settings updated: Settings) throws {
        guard !data.isEmpty else { throw CocoaError(.fileWriteUnknown) }
        try prepareDirectory()
        let url = Self.imageURL(id, in: directory)
        try data.write(to: url, options: .atomic)
        do {
            try save(updated)
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }
}

/// The preview and export share one crop in orientation-correct source pixels.
nonisolated struct ChatPhotoCrop: Equatable, Sendable {
    private var center = CGPoint(x: 0.5, y: 0.5)
    private var zoom: CGFloat = 1

    func sourceRect(image: CGSize, viewport: CGSize) -> CGRect {
        guard image.width > 0, image.height > 0, viewport.width > 0, viewport.height > 0 else { return .zero }
        let scale = max(viewport.width / image.width, viewport.height / image.height) * zoom
        let width = min(image.width, viewport.width / scale)
        let height = min(image.height, viewport.height / scale)
        let x = min(max(center.x * image.width - width / 2, 0), image.width - width)
        let y = min(max(center.y * image.height - height / 2, 0), image.height - height)
        return CGRect(x: x, y: y, width: width, height: height)
    }

    static func squarePixelRect(_ rect: CGRect, in bounds: CGRect) -> CGRect {
        let side = max(1, min(rect.width, rect.height).rounded(.down))
        let x = min(max((rect.midX - side / 2).rounded(), bounds.minX), bounds.maxX - side)
        let y = min(max((rect.midY - side / 2).rounded(), bounds.minY), bounds.maxY - side)
        return CGRect(x: x, y: y, width: side, height: side)
    }

    func adjusted(image: CGSize, viewport: CGSize, magnification: CGFloat, translation: CGSize) -> Self {
        guard image.width > 0, image.height > 0, viewport.width > 0, viewport.height > 0 else { return self }
        var next = self
        next.zoom = min(max(zoom * magnification, 1), 5)
        let rect = next.sourceRect(image: image, viewport: viewport)
        next.center.x = (rect.midX - translation.width * rect.width / viewport.width) / image.width
        next.center.y = (rect.midY - translation.height * rect.height / viewport.height) / image.height
        let clamped = next.sourceRect(image: image, viewport: viewport)
        next.center = CGPoint(x: clamped.midX / image.width, y: clamped.midY / image.height)
        return next
    }
}

/// Same selected/latest records as the detail surfaces; production never uses
/// the DEBUG mock factory or inferred token/cache counts.
