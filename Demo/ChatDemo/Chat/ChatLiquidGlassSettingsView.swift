import SwiftUI
import UIKit

/// Liquid Glass — Figma `Chat/settings2` (528:6112).
///
/// The preview is built from the SAME live wallpaper and glass components as
/// Chat: the current `ChatAppearanceStore.selection` (or real Chat fallback),
/// the existing wallpaper artwork/crop helpers, the incoming surface backdrop
/// and the composer glass group.
struct ChatLiquidGlassSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var appearance = ChatAppearanceStore.shared
    @ObservedObject private var debugSettings = ChatGlassSettings.shared

    private var appliedWallpaper: ChatWallpaperID {
        appearance.selection ?? ChatWallpaperID(scene: ChatWallpaperScene.mockDefault)
    }

    private var appliedScene: ChatWallpaperScene {
        appearance.scene(for: appliedWallpaper)
    }

    private var appliedArtwork: ChatWallpaperArtwork? {
        ChatAppearanceImages.artwork(for: appliedWallpaper, in: appearance)
    }

    private var depth: ChatGlassDepth {
        appearance.effectiveGlassDepth(for: appliedScene)
    }

    /// The single tint slider is meaningful only while at least one of the
    /// two selected materials actually consumes the shared depth tint.
    private var usesTint: Bool {
        appearance.incomingMaterial.usesDepthTint || appearance.sendGlassMode.usesDepthTint
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ChatSettingsHeader(title: "Liquid Glass") { dismiss() }

                ChatSettingsSectionTitle("预览")
                    .padding(.top, 25)

                previewPanel
                    .padding(.top, 19)

                selectorCard
                    .padding(.top, 20)

                tintHeader
                    .padding(.top, 25)
                    .opacity(usesTint ? 1 : 0.45)

                tintSlider
                    .padding(.top, 11)
                    .padding(.horizontal, 7)
                    .disabled(!usesTint)
                    .opacity(usesTint ? 1 : 0.45)
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 40)
        }
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .accessibilityIdentifier("chat.settings.liquidGlass.page")
    }

    // MARK: Preview

    private var previewPanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            ChatGlassPreviewBubble(scene: appliedScene)
                .padding(.leading, 24)
                .padding(.top, 34)

            ChatGlassPreviewComposer(depth: depth, scene: appliedScene)
                .padding(.horizontal, 23)
                .padding(.top, 31)

            Spacer(minLength: 24)
        }
        .frame(maxWidth: .infinity, minHeight: 173, alignment: .topLeading)
        .background {
            ChatWallpaperView(scene: appliedScene)
                .environment(\.chatWallpaperArtwork, appliedArtwork)
        }
        .clipShape(.rect(cornerRadius: 18))
        .environment(\.chatWallpaperArtwork, appliedArtwork)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Selectors

    private var selectorCard: some View {
        VStack(spacing: 0) {
            selectionRow(
                title: "深浅",
                selection: depth,
                options: ChatGlassDepth.allCases,
                titleFor: \.title
            ) { newDepth in
                try? appearance.setGlassDepth(newDepth, for: appliedWallpaper)
            }

            rowSeparator

            selectionRow(
                title: "消息气泡",
                selection: appearance.incomingMaterial,
                options: ChatIncomingMaterial.allCases,
                titleFor: \.title
            ) { material in
                try? appearance.setIncomingMaterial(material)
            }

            rowSeparator

            selectionRow(
                title: "输入框",
                selection: appearance.sendGlassMode,
                options: ChatSendGlassMode.allCases,
                titleFor: \.title
            ) { mode in
                try? appearance.setSendGlassMode(mode)
            }
        }
        .background(ChatSettingsCardBackground())
        .clipShape(.rect(cornerRadius: 18))
        .shadow(color: .black.opacity(0.08), radius: 15.5, x: 0, y: 4)
    }

    private var rowSeparator: some View {
        Rectangle()
            .fill(Color(uiColor: .separator))
            .frame(height: 0.5)
            .padding(.horizontal, 17)
    }

    private func selectionRow<Value: Identifiable & Equatable>(
        title: String,
        selection: Value,
        options: [Value],
        titleFor: KeyPath<Value, String>,
        onSelect: @escaping (Value) -> Void
    ) -> some View {
        let valueColor = Color(uiColor: .systemGray3)
        return Menu {
            ForEach(options) { option in
                Button {
                    onSelect(option)
                } label: {
                    if option == selection {
                        Label(option[keyPath: titleFor], systemImage: "checkmark")
                    } else {
                        Text(option[keyPath: titleFor])
                    }
                }
            }
        } label: {
            HStack(spacing: 12) {
                Text(title)
                    .font(.chatPingFang(16, relativeTo: .body))
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
                Text(selection[keyPath: titleFor])
                    .font(.chatPingFang(16, relativeTo: .body))
                    .foregroundStyle(valueColor)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(valueColor)
            }
            .padding(.horizontal, 26)
            .frame(minHeight: 54.5)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("chat.settings.liquidGlass.\(title)")
    }

    // MARK: Tint

    private var tintHeader: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            ChatSettingsSectionTitle("Tint滑块")
            Spacer(minLength: 0)
            Text("\(depth.tintIsBlack ? "黑色" : "白色") tint · \(Int((appearance.tint(for: depth) * 100).rounded()))%")
                .font(.chatPingFang(13, relativeTo: .footnote))
                .foregroundStyle(Color(uiColor: .systemGray))
        }
        .accessibilityElement(children: .combine)
    }

    private var tintSlider: some View {
        Slider(value: Binding(
            get: { appearance.tint(for: depth) },
            set: { setTint($0) }
        ), in: 0...0.5, step: 0.01)
        .accessibilityLabel("Tint滑块")
        .accessibilityValue("\(depth.tintIsBlack ? "黑色" : "白色") tint \(Int((appearance.tint(for: depth) * 100).rounded()))%")
        .accessibilityIdentifier("chat.settings.liquidGlass.tint")
    }

    private func setTint(_ value: Double) {
        try? appearance.setTint(value, for: depth)
    }
}

// MARK: - Preview building blocks

/// Exactly one incoming sample bubble on the left, using the shared
/// `ChatIncomingSurfaceBackdrop` (never a fake blur/opacity-only copy).
private struct ChatGlassPreviewBubble: View {
    let scene: ChatWallpaperScene

    private var shape: ChatBubbleShape {
        ChatBubbleShape(cornerRadii: .incoming, tail: .none)
    }

    var body: some View {
        ChatIncomingSurfaceBackdrop(scene: scene, shape: shape)
            .overlay {
                Text("这是一串消息。")
                    .font(.chatPingFang(16, relativeTo: .body))
                    .foregroundStyle(scene.wallpaperForeground)
                    .multilineTextAlignment(.trailing)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.leading, 12)
                    .padding(.trailing, 16)
                    .padding(.vertical, 9)
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .frame(width: 154, height: 40)
    }
}

/// The real send-group configuration (Plus + composer pill) with the selected
/// material mode and shared depth tint. Non-interactive: no keyboard, no send.
private struct ChatGlassPreviewComposer: View {
    let depth: ChatGlassDepth
    let scene: ChatWallpaperScene
    @ObservedObject private var debugSettings = ChatGlassSettings.shared

    private var placeholder: Color { scene.wallpaperForeground.opacity(0.3) }

    var body: some View {
        GlassEffectContainer(spacing: 4.5) {
            HStack(spacing: 5) {
                ChatWindowGlassButton(symbol: "plus", label: "预览加号", size: 40,
                                      glass: debugSettings.sendGlass(for: depth),
                                      iconColor: scene.wallpaperForeground) { }

                HStack(spacing: 6) {
                    Text("说点什么")
                        .font(.chatPingFang(16, relativeTo: .body))
                        .foregroundStyle(placeholder)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    Spacer(minLength: 0)
                    Image(systemName: "waveform")
                        .font(.system(size: 16))
                        .foregroundStyle(placeholder)
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, minHeight: 40, maxHeight: 40)
                .glassEffect(debugSettings.sendGlass(for: depth).interactive(), in: .rect(cornerRadius: 22))
            }
        }
    }
}
