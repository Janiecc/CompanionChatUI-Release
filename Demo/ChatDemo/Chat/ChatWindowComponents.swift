import SwiftUI

extension ChatWallpaperScene {
    var wallpaperForeground: Color { self == .deepBlue ? .white : .black }
}

struct ChatWallpaperView: View {
    let scene: ChatWallpaperScene
    @Environment(\.chatWallpaperArtwork) private var artwork

    var body: some View {
        Color.clear
            .overlay {
                (artwork.map { Image(uiImage: $0.image) } ?? Image(scene.assetName))
                    .resizable()
                    .scaledToFill()
            }
            .clipped()
            .accessibilityHidden(true)
    }
}


struct ChatWindowAvatar: View {
    let participant: ChatParticipantPreview
    let size: CGFloat
    /// Every avatar observes the shared store so a assistant/viewer avatar change
    /// refreshes all display positions (chat home, window header, bubbles,
    /// Info, model config) without re-entering or restarting anything.
    @ObservedObject private var appearance = ChatAppearanceStore.shared

    var body: some View {
        // Explicit URL first (preview plumbing), then the owner's stored
        // avatar; falls back to the participant's default asset.
        let customURL = participant.avatarFileURL ?? appearance.avatarURL(for: participant.avatarOwner)
        let photo = customURL.flatMap { ChatAppearanceImages.image(at: $0) }
        Group {
            if let photo {
                Image(uiImage: photo).resizable().scaledToFill()
            } else {
                Circle().fill(Color.chatInfoAccent)
                    .overlay {
                        Image(systemName: participant.avatarSymbol)
                            .font(.system(size: size * 0.39, weight: .semibold))
                            .foregroundStyle(.white)
                    }
            }
        }
            .frame(width: size, height: size)
            .clipShape(.circle)
            .accessibilityHidden(true)
    }
}

struct ChatWindowName: View {
    let name: String
    let scene: ChatWallpaperScene
    var showsChevron = false

    @ObservedObject private var debugSettings = ChatGlassSettings.shared

    var body: some View {
        HStack(spacing: 6) {
            Text(name)
                .font(.chatPingFang(16, weight: .medium, relativeTo: .body))
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .opacity(0.5)
            }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 15)
        .frame(minWidth: showsChevron ? 89 : nil, minHeight: 29)
        .environment(\.colorScheme, scene == .deepBlue ? .dark : .light)
        .glassEffect(debugSettings.tintedGlass(for: scene, interactive: showsChevron), in: .capsule)
    }
}


struct ChatIncomingBubbleSurface: View {
    let scene: ChatWallpaperScene
    /// Issue #222: only the last message of a sender run owns the tail.
    var tail: ChatBubbleTail = .none

    private var shape: ChatBubbleShape {
        ChatBubbleShape(cornerRadii: .incoming, tail: tail)
    }

    var body: some View {
        ChatIncomingSurfaceBackdrop(scene: scene, shape: shape)
    }
}

struct ChatTranscriptTimestamp: View {
    static let laneHeight: CGFloat = 22

    let text: String

    var body: some View {
        Text(text)
            .font(.chatPingFang(12, relativeTo: .caption))
            .foregroundStyle(.white.opacity(0.7))
            .shadow(color: .black.opacity(0.8), radius: 2)
            .frame(minHeight: Self.laneHeight)
    }
}


struct ChatLargeEmojiView: View {
    let presentation: ChatLargeEmojiPresentation

    static let previewShape = RoundedRectangle(cornerRadius: 18, style: .continuous)

    var body: some View {
        Text(presentation.text)
            .font(.system(size: presentation.pointSize))
            .fixedSize()
    }
}

struct ChatTranscriptDateSeparator: View {
    let text: String
    let startsGroup: Bool

    var body: some View {
        Text(text)
            .font(.chatPingFang(12, weight: .medium, relativeTo: .caption))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.8), radius: 2)
            .frame(maxWidth: .infinity, minHeight: 22)
            .padding(.top, startsGroup ? 0 : 8)
    }
}


struct ChatAttachmentPanel: View {
    var bottomInset: CGFloat = 0
    let scene: ChatWallpaperScene
    let onSelect: (ChatAttachmentAction) -> Void

    @ObservedObject private var debugSettings = ChatGlassSettings.shared

    private static let columns = 3
    /// Current grid capacity: 3 columns × 2 rows in the fixed 258pt panel.
    /// Future attachment/tool entries page automatically onto the next page.
    private static let rowsPerPage = 2

    private var pages: [[ChatAttachmentAction]] {
        ChatAttachmentAction.allCases.chunked(into: Self.columns * Self.rowsPerPage)
    }

    var body: some View {
        TabView {
            ForEach(Array(pages.enumerated()), id: \.offset) { _, actions in
                grid(actions)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: pages.count > 1 ? .automatic : .never))
        .indexViewStyle(.page(backgroundDisplayMode: .never))
        .frame(height: 258)
        // Bottom safe area is part of the glass surface's layout height, so the
        // glass runs continuously to the screen bottom (no negative padding).
        .padding(.bottom, bottomInset)
        .glassEffect(debugSettings.tintedGlass(for: scene), in: UnevenRoundedRectangle(
            topLeadingRadius: 24, bottomLeadingRadius: 0,
            bottomTrailingRadius: 0, topTrailingRadius: 24
        ))
        .accessibilityIdentifier("chat.attachments")
    }

    private func grid(_ actions: [ChatAttachmentAction]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: Self.columns), spacing: 23) {
            ForEach(actions) { action in
                Button { onSelect(action) } label: {
                    VStack(spacing: 5) {
                        Image(systemName: action.symbol)
                            .font(.system(size: 22))
                            .foregroundStyle(.white)
                            .frame(width: 60, height: 60)
                            .background(
                                scene == .lightBlue ? .black.opacity(0.30) : Color(uiColor: .systemGray).opacity(0.25),
                                in: .circle
                            )
                        Text(action.rawValue)
                            .font(.chatPingFang(14, relativeTo: .subheadline))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.8), radius: 2)
                            .frame(minHeight: 22)
                            .transition(.opacity)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("当前为本地 Mock，点击查看功能状态")
                .accessibilityIdentifier("chat.attachment.\(action.id)")
            }
        }
        .padding(.horizontal, 22)
        .padding(.top, 48)
        .padding(.bottom, 13)
        .frame(maxWidth: .infinity)
    }
}

private extension Array {
    func chunked(into size: Int) -> [[Element]] {
        guard size > 0 else { return [self] }
        return stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}


struct ChatWindowGlassButton: View {
    let symbol: String
    let label: String
    var size: CGFloat = 40
    var glass: Glass = .regular
    var glassNamespace: Namespace.ID?
    var glassID = "chat.glass.button"
    var iconColor: Color? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Group {
                if let glassNamespace { icon.glassEffectID(glassID, in: glassNamespace) }
                else { icon }
            }
            .padding(size < 44 ? 2 : 0)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    private var icon: some View {
        Image(systemName: symbol)
            .font(.system(size: size == 50 ? 20 : 18))
            .foregroundStyle(iconColor ?? Color.primary)
            .frame(width: size, height: size)
            .glassEffect(glass.interactive(), in: .circle)
    }
}

struct ChatOutgoingBubbleSurface: View {
    var tail: ChatBubbleTail = .none

    var body: some View {
        let shape = ChatBubbleShape(cornerRadii: .outgoing, tail: tail)
        GeometryReader { geometry in
            shape.fill(Color(red: 0, green: 136 / 255, blue: 1))
                .frame(width: geometry.size.width, height: geometry.size.height + shape.tailOutset)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
