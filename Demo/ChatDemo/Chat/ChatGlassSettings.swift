import Combine
import SwiftUI

@MainActor
final class ChatGlassSettings: ObservableObject {
    static let shared = ChatGlassSettings()

    private let store = ChatAppearanceStore.shared
    private var storeObserver: AnyCancellable?

    private init() {
        storeObserver = store.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
    }

    var incomingMaterial: ChatIncomingMaterial {
        get { store.incomingMaterial }
        set { try? store.setIncomingMaterial(newValue) }
    }

    var sendGlassMode: ChatSendGlassMode {
        get { store.sendGlassMode }
        set { try? store.setSendGlassMode(newValue) }
    }

    /// The current effective depth for a resolved scene. Provided for the
    /// hosted composer revision; tint color itself is always scene-derived.
    func effectiveGlassDepth(for scene: ChatWallpaperScene) -> ChatGlassDepth {
        store.effectiveGlassDepth(for: scene)
    }

    var lightTint: Double {
        get { store.lightTint }
        set { try? store.setTint(newValue, for: .light) }
    }

    var darkTint: Double {
        get { store.darkTint }
        set { try? store.setTint(newValue, for: .dark) }
    }

    func tint(for depth: ChatGlassDepth) -> Double {
        store.tint(for: depth)
    }

    func setTint(_ value: Double, for depth: ChatGlassDepth) {
        try? store.setTint(value, for: depth)
    }
}

extension ChatGlassSettings {
    /// Tint color for the glass surfaces: black for 深色, white for 浅色, at
    /// the stored intensity (0%–50%). Colors the MATERIAL only — never the
    /// bubble's or the text's opacity.
    ///
    /// The scene is the caller's resolved scene. Wallpaper Finder passes its
    /// local preview scene, so its own 自动/浅色/深色 editing always wins there;
    /// Settings writes that same per-wallpaper mode.
    func tintColor(for scene: ChatWallpaperScene) -> Color {
        tintColor(for: effectiveGlassDepth(for: scene))
    }

    func tintColor(for depth: ChatGlassDepth) -> Color {
        let opacity = tint(for: depth)
        return (depth.tintIsBlack ? Color.black : Color.white).opacity(opacity)
    }

    /// Unified Chat Window glass: the confirmed tinted clear glass with the
    /// shared depth tint. Interactive controls pass interactive: true
    /// (press feedback preserved); non-interactive surfaces (panels,
    /// bubbles) keep the plain value.
    func tintedGlass(for scene: ChatWallpaperScene, interactive: Bool = false) -> Glass {
        let tinted: Glass = .clear.tint(tintColor(for: scene))
        return interactive ? tinted.interactive() : tinted
    }

    func tintedGlass(for depth: ChatGlassDepth, interactive: Bool = false) -> Glass {
        let tinted: Glass = .clear.tint(tintColor(for: depth))
        return interactive ? tinted.interactive() : tinted
    }

    /// The send container's base material, applied to EVERY glass inside the
    /// send group (plus button + composer) so the container never mixes
    /// variants. D is exactly the window-wide Clear + Tint config.
    func sendGlass(for scene: ChatWallpaperScene) -> Glass {
        sendGlass(tint: tintColor(for: scene), mode: sendGlassMode)
    }

    func sendGlass(for depth: ChatGlassDepth) -> Glass {
        sendGlass(tint: tintColor(for: depth), mode: sendGlassMode)
    }

    private func sendGlass(tint: Color, mode: ChatSendGlassMode) -> Glass {
        switch mode {
        case .aRegularBaseline: .regular
        case .bClear: .clear
        case .cRegularTint: .regular.tint(tint)
        case .dClearTint: .clear.tint(tint)
        }
    }
}
