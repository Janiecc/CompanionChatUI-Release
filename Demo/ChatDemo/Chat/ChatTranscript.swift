import ChatMotion
import SwiftUI

struct ChatTranscript: View {
    let messages: [ChatMessagePreview]
    let width: CGFloat
    let scene: ChatWallpaperScene
    let transition: AnyTransition
    var calendar: Calendar = .current
    var quoteText: ((ChatQuoteInfo, String) -> String)?
    var onOpenPhotos: ((ChatPhotoViewerRequest) -> Void)?
    var onMenu: ((ChatMessageAction, ChatMessagePreview) -> Void)?
    var onProcessDetail: ((ChatProcessRequest) -> Void)?
    var activeTurns: [ChatProcessTurn] = []
    var motion: GavanieMotionProvider?
    var removal: ChatRemovalRequest?
    var onRemove: ((ChatRemovalRequest) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var settings = ChatGlassSettings.shared

    var body: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(Array(messages.enumerated()), id: \.element.id) { index, message in
                let startsGroup = ChatMessagePreview.startsGroup(at: index, in: messages, calendar: calendar)
                let endsGroup = ChatMessagePreview.endsGroup(at: index, in: messages, calendar: calendar)
                // Keep each message and its optional process rows in one lazy item.
                VStack(spacing: 0) {
                    if let motion {
                        motion.row(id: message.id, baseLineHeight: ChatComposerEditor.bodyFont().lineHeight) { progress in
                            row(message, startsGroup: startsGroup, endsGroup: endsGroup, progress: progress)
                                .padding(.top, spacing(index: index, startsGroup: startsGroup))
                        }
                    } else {
                        row(message, startsGroup: startsGroup, endsGroup: endsGroup)
                            .padding(.top, spacing(index: index, startsGroup: startsGroup))
                            .transition(transition)
                    }
                    if let turn = activeTurns.first(where: { $0.id == message.id }) {
                        VStack(alignment: .leading, spacing: 6) {
                            ChatProcessRows(steps: turn.steps, turnID: turn.id, animatesInsertion: true, onDetail: onProcessDetail)
                            GavanieMotionProvider.loading(glass: loadingGlass, dark: scene == .deepBlue, reduceMotion: reduceMotion)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 16)
                        .accessibilityIdentifier("chat.process.loading")
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity)
    }
    private var loadingGlass: Glass? {
        switch settings.incomingMaterial {
        case .nativeUltraThin, .customOptics: nil
        case .clearLiquidGlass: .clear
        case .tintedClearGlass: settings.tintedGlass(for: scene)
        }
    }

    private func spacing(index: Int, startsGroup: Bool) -> CGFloat {
        index == 0 ? 0 : startsGroup ? 16 : 8
    }

    private func row(_ message: ChatMessagePreview, startsGroup: Bool, endsGroup: Bool,
                     progress: CGFloat = 1) -> some View {
        let request = removal.flatMap { $0.message.id == message.id ? $0 : nil }
        let isRecalling = request?.event == .recall
        let dissolves = isRecalling && message.role == .user && motion?.activeMessageID != message.id
            && !message.isPhotoMessage && !message.isStickerMessage && !reduceMotion
        return VStack(spacing: 16) {
            if let separator = message.separatorDisplay {
                ChatTranscriptDateSeparator(text: separator, startsGroup: startsGroup)
            }
            GavanieMotionProvider.removal(
                message.isRecallNotice ? .recall : request?.event, id: message.id, reduceMotion: reduceMotion,
                dissolvesTextBubble: dissolves,
                onCommit: { if let request { onRemove?(request) } }
            ) {
                ChatRecallNotice()
                    .accessibilityIdentifier("chat.recallNotice.\(message.id)")
            } content: { removalFrame in
                ChatWindowMessageRow(
                    message: message, endsGroup: endsGroup,
                    availableWidth: width - 32, scene: scene,
                    resolvedQuoteText: message.quote.map { quoteText?($0, message.conversationID) ?? $0.snapshot },
                    onOpenPhotos: onOpenPhotos, onMenu: onMenu, onProcessDetail: onProcessDetail,
                    motion: motion, sendProgress: progress, removalFrame: removalFrame
                )
            }
        }
    }

}

private struct ChatRecallNotice: View {
    var body: some View {
        ChatTranscriptTimestamp(text: ChatMessageRecallInfo.noticeText)
            .frame(maxWidth: .infinity, alignment: .center)
    }
}

struct ChatRemovalRequest {
    let event: ChatRemovalEvent
    let message: ChatMessagePreview
}

enum ChatMessageAction: String, CaseIterable {
    case copy, quote, recall, delete

    var title: String {
        switch self {
        case .copy: "拷贝"
        case .quote: "引用回复"
        case .recall: "撤回"
        case .delete: "删除"
        }
    }

    var symbol: String {
        switch self {
        case .copy: "doc.on.doc"
        case .quote: "arrowshape.turn.up.left"
        case .recall: "arrow.uturn.backward"
        case .delete: "trash"
        }
    }
}

private struct ChatWindowMessageRow: View {
    let message: ChatMessagePreview
    let endsGroup: Bool
    let availableWidth: CGFloat
    let scene: ChatWallpaperScene
    let resolvedQuoteText: String?
    let onOpenPhotos: ((ChatPhotoViewerRequest) -> Void)?
    let onMenu: ((ChatMessageAction, ChatMessagePreview) -> Void)?
    let onProcessDetail: ((ChatProcessRequest) -> Void)?
    let motion: GavanieMotionProvider?
    let sendProgress: CGFloat
    let removalFrame: ChatRemovalPresentation

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var settings = ChatGlassSettings.shared

    private var incoming: Bool { message.role == .assistant }
    private var largeEmoji: ChatLargeEmojiPresentation? { ChatLargeEmojiPresentationPolicy.presentation(for: message) }
    private var bubbleWidth: CGFloat { max(80, availableWidth - 120) }
    private var tail: ChatBubbleTail {
        if motion?.hasRetiringTail(message.id) == true { return .right }
        return .ownership(role: message.role, endsGroup: endsGroup)
    }
    private var bubbleShape: ChatBubbleShape {
        let radii: ChatBubbleCornerRadii = incoming ? .incoming : .outgoing
        return ChatBubbleShape(cornerRadii: radii, tail: tail)
    }

    var body: some View {
        Group {
            if message.isRecallNotice {
                Color.clear.frame(height: ChatTranscriptTimestamp.laneHeight)
            } else {
                HStack(alignment: .top, spacing: 0) {
                    if !incoming { Spacer(minLength: 0) }

                    VStack(alignment: incoming ? .leading : .trailing, spacing: 6) {
                        ChatProcessRows(steps: message.processSteps, turnID: message.responseID ?? message.id, onDetail: onProcessDetail)
                        removalFrame.bubble(tailOutset: largeEmoji == nil ? bubbleShape.tailOutset : 0) {
                            if incoming, message.responseID != nil, motion != nil {
                                GavanieMotionProvider.incomingHandoff(width: bubbleWidth, delivering: true,
                                    reduceMotion: reduceMotion, preservesGlass: settings.incomingMaterial == .clearLiquidGlass
                                        || settings.incomingMaterial == .tintedClearGlass) { content }
                            } else {
                                content
                            }
                        }
                        if endsGroup {
                            Group {
                                if let motion, !incoming {
                                    motion.metadata(id: message.id, isMedia: message.isPhotoMessage || message.isStickerMessage,
                                                    timestamp: message.groupEndTimestamp,
                                                    glass: settings.tintedGlass(for: scene), laneHeight: ChatTranscriptTimestamp.laneHeight) {
                                        ChatTranscriptTimestamp(text: $0)
                                    }
                                } else {
                                    ChatTranscriptTimestamp(text: message.groupEndTimestamp)
                                }
                            }
                            .opacity(removalFrame.metadataOpacity)
                        }
                    }
                    .frame(maxWidth: bubbleWidth, alignment: incoming ? .leading : .trailing)

                    if incoming { Spacer(minLength: 0) }
                }
            }
        }
        .accessibilityIdentifier("chat.message.\(message.id)")
    }

    @ViewBuilder private var content: some View {
        if let sticker = message.sticker {
            mediaPresentation {
                ChatStickerMessageView(sticker: sticker)
            }
            .contextMenu { menu }
        } else if message.isPhotoMessage {
            mediaPresentation {
                ChatPhotoMessageView(photos: message.photos, maxWidth: bubbleWidth, onOpen: onOpenPhotos)
            }
                .contentShape(.contextMenuPreview, RoundedRectangle(cornerRadius: 18))
                .contextMenu { menu }
        } else if let emoji = largeEmoji {
            ChatLargeEmojiView(presentation: emoji)
                .opacity(motion?.hidesFormalEmoji(message.id) == true ? 0 : 1)
                .animation(nil, value: motion?.hidesFormalEmoji(message.id))
                .onGeometryChange(for: CGRect?.self, of: landingFrame) { if let frame = $0 { motion?.recordLanding(message.id, frame: frame) } }
                .contentShape(.contextMenuPreview, ChatLargeEmojiView.previewShape)
                .contextMenu { menu }
        } else {
            bubble
                .onGeometryChange(for: CGRect?.self, of: landingFrame) { if let frame = $0 { motion?.recordLanding(message.id, frame: frame) } }
                .contentShape(.contextMenuPreview, ChatBubblePreviewShape(cornerRadii: bubbleShape.cornerRadii, tail: tail))
                .contextMenu { menu }
        }
    }

    @ViewBuilder private func mediaPresentation<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if let motion, !incoming {
            motion.outgoingMedia(id: message.id, progress: sendProgress, content: content)
        } else {
            content()
        }
    }

    private func landingFrame(_ geometry: GeometryProxy) -> CGRect? {
        motion?.tracksLanding(message.id) == true ? geometry.frame(in: .global) : nil
    }

    @ViewBuilder private var bubble: some View {
        if let motion, !incoming, motion.ownsBubble(message.id) {
            motion.outgoingBubble(id: message.id, progress: sendProgress, hasTail: tail == .right, endsGroup: endsGroup) {
                bubbleText
            }
        } else {
            bubbleText.background {
                if incoming {
                    ChatIncomingSurfaceBackdrop(scene: scene, shape: bubbleShape)
                } else {
                    ChatOutgoingBubbleSurface(tail: tail)
                }
            }
        }
    }

    private var bubbleText: some View {
        let foreground = incoming ? scene.wallpaperForeground : .white
        let insets: (leading: CGFloat, trailing: CGFloat) = if !incoming {
            (19, 18)
        } else {
            switch (message.incomingLayout, scene) {
            case (.continuation, .lightBlue): (24.2727, 34.7273)
            case (.continuation, .deepBlue): (20.2727, 38.7273)
            case (.toolReply, .lightBlue): (17, 24)
            default: (24, 18)
            }
        }
        return VStack(alignment: .leading, spacing: 5) {
            if let quote = message.quote, let resolvedQuoteText {
                VStack(alignment: .leading, spacing: 2) {
                    Text(quote.authorName)
                        .font(.chatPingFang(12, weight: .medium, relativeTo: .caption))
                        .foregroundStyle(foreground.opacity(0.75))
                        .lineLimit(1)
                    Text(resolvedQuoteText)
                        .font(.chatPingFang(12, relativeTo: .caption))
                        .foregroundStyle(foreground.opacity(0.6))
                        .lineLimit(1)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 6)
                .background {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(incoming && scene == .lightBlue ? .black.opacity(0.06) : .white.opacity(0.18))
                }
            }
            Text(message.text)
                .font(.chatPingFang(16, relativeTo: .body))
                .foregroundStyle(foreground)
                .lineSpacing(0)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("chat.message.body")
        }
        .padding(.leading, insets.leading)
        .padding(.trailing, insets.trailing)
        .padding(.vertical, 9)
    }

    @ViewBuilder private var menu: some View {
        if let onMenu {
            if !message.text.isEmpty {
                Button(ChatMessageAction.copy.title, systemImage: ChatMessageAction.copy.symbol) { onMenu(.copy, message) }
                Button(ChatMessageAction.quote.title, systemImage: ChatMessageAction.quote.symbol) { onMenu(.quote, message) }
            }
            if !incoming {
                Section {
                    Button(ChatMessageAction.recall.title, systemImage: ChatMessageAction.recall.symbol) { onMenu(.recall, message) }
                }
            }
            Section {
                Button(ChatMessageAction.delete.title, systemImage: ChatMessageAction.delete.symbol, role: .destructive) {
                    onMenu(.delete, message)
                }
            }
        }
    }
}

struct ChatIncomingSurfaceBackdrop: View {
    let scene: ChatWallpaperScene
    let shape: ChatBubbleShape

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.displayScale) private var displayScale
    @Environment(\.chatWallpaperArtwork) private var wallpaperArtwork
    @Environment(\.chatWallpaperFrame) private var wallpaperFrame
    @ObservedObject private var settings = ChatGlassSettings.shared

    var body: some View {
        GeometryReader { geometry in
            Group {
                if reduceTransparency {
                    shape.fill(scene == .deepBlue ? .black : .white)
                } else {
                    switch settings.incomingMaterial {
                    case .customOptics:
                        let drawing = CGSize(width: geometry.size.width, height: geometry.size.height + shape.tailOutset)
                        let bubbleFrame = CGRect(origin: geometry.frame(in: .global).origin, size: drawing)
                        if let artwork = wallpaperArtwork,
                           let image = GavanieMotionProvider.incomingOptics(wallpaper: artwork.image,
                                identity: String(describing: artwork.id), wallpaperFrame: artwork.frame(in: wallpaperFrame),
                                bubbleFrame: bubbleFrame, scale: displayScale) {
                            Image(uiImage: image).resizable()
                                .overlay { shape.fill((scene == .deepBlue ? Color.black : Color.white).opacity(0.3)) }
                        } else {
                            shape.fill(.ultraThinMaterial)
                        }
                    case .nativeUltraThin:
                        shape.fill(.ultraThinMaterial)
                    case .clearLiquidGlass:
                        Color.clear.glassEffect(.clear, in: shape)
                    case .tintedClearGlass:
                        Color.clear.glassEffect(.clear.tint(settings.tintColor(for: scene)), in: shape)
                    }
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height + shape.tailOutset)
            .environment(\.colorScheme, scene == .deepBlue ? .dark : .light)
            .clipShape(shape)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension ChatBubbleCornerRadii {
    static let outgoing = Self(topLeading: 18, topTrailing: 18, bottomTrailing: 18, bottomLeading: 18)
}
