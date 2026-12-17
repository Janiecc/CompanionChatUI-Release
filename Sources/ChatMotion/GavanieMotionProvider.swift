// CompanionChatUI © 2026 Janiecc.
// Source-available under LICENSE. Provenance marker: CCUI-JANIECC-2026-A17.

#if os(iOS)
import Combine
import SwiftUI
import UIKit

#if canImport(GavanieMotion)
import GavanieMotion
#endif

public enum ChatRemovalEvent: Equatable {
    case recall, delete
}

public struct ChatComposerMotionFrame {
    public let height: CGFloat
    public let heldText: String?
    public let heldEmojiSize: CGFloat?
    public let heldTextOffset: CGFloat
    public let sendOpacity: Double
    public let capsuleFill: Color
    public let capsuleHighlight: Color
}

public enum ChatInfoCacheStage: Int, Equatable {
    case idle, requestIssued, responseReceived, decoded, mapped, ready, failed
}

@MainActor
public struct ChatInfoRevealPresentation {
    #if canImport(GavanieMotion)
    fileprivate let renderer: GavanieChatInfoRevealPresentation
    #endif

    @ViewBuilder public func reveal<Content: View>(dark: Bool, @ViewBuilder content: () -> Content) -> some View {
        #if canImport(GavanieMotion)
        renderer.reveal(dark: dark, content: content)
        #else
        content().background {
            Rectangle().fill(.ultraThinMaterial)
                .environment(\.colorScheme, dark ? .dark : .light)
                .ignoresSafeArea()
        }
        #endif
    }
}

@MainActor
public final class GavanieMotionProvider: ObservableObject, ChatMotionProviding {
    #if canImport(GavanieMotion)
    private let engine = GavanieSendMotion()
    private let infoEngine = GavanieChatInfoMotion()
    private var observation: AnyCancellable?
    private var infoObservation: AnyCancellable?
    #else
    @Published private var fallbackInfoPresented = false
    #endif

    public init() {
        #if canImport(GavanieMotion)
        observation = engine.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }
        infoObservation = infoEngine.objectWillChange.sink { [weak self] in self?.objectWillChange.send() }
        #endif
    }

    public static var isAdvancedAvailable: Bool {
        #if canImport(GavanieMotion)
        true
        #else
        false
        #endif
    }

    public var activeMessageID: UUID? {
        #if canImport(GavanieMotion)
        engine.activeMessageID
        #else
        nil
        #endif
    }

    public func animation(for event: ChatMotionEvent, reduceMotion: Bool) -> Animation? {
        if Self.isAdvancedAvailable && (event == .message || event == .info || event == .panel) { return nil }
        return DefaultChatMotionProvider().animation(for: event, reduceMotion: reduceMotion)
    }

    public func transition(for event: ChatMotionEvent, reduceMotion: Bool) -> AnyTransition {
        if Self.isAdvancedAvailable && (event == .message || event == .info) { return .identity }
        return DefaultChatMotionProvider().transition(for: event, reduceMotion: reduceMotion)
    }

    public func attachEditor(_ editor: UITextView) {
        #if canImport(GavanieMotion)
        engine.attachEditor(editor)
        #endif
    }

    public func recordComposer(_ frame: CGRect) {
        #if canImport(GavanieMotion)
        engine.recordComposer(frame)
        #endif
    }

    public func recordHeader(_ frame: CGRect) {
        #if canImport(GavanieMotion)
        engine.recordHeader(frame)
        #endif
    }

    public func recordTranscript(_ frame: CGRect) {
        #if canImport(GavanieMotion)
        engine.recordTranscript(frame)
        #endif
    }

    public func recordTranscriptBottom(_ y: CGFloat) {
        #if canImport(GavanieMotion)
        engine.recordTranscriptBottom(y)
        #endif
    }

    public func recordLanding(_ id: UUID, frame: CGRect) {
        #if canImport(GavanieMotion)
        engine.recordTarget(id: id, frame: frame)
        #endif
    }

    public func prepareSend(id: UUID, text: String, emojiSize: CGFloat?, retiringTailOf previousID: UUID?,
                            restingEditorHeight: CGFloat, reduceMotion: Bool) {
        #if canImport(GavanieMotion)
        if !reduceMotion {
            engine.prepareSend(id: id, text: text, emojiSize: emojiSize, retiringTailOf: previousID,
                               restingEditorHeight: restingEditorHeight)
        }
        #endif
    }

    public func startSend(_ id: UUID) {
        #if canImport(GavanieMotion)
        engine.start(id)
        #endif
    }

    public func prepareMediaSend(_ id: UUID, reduceMotion: Bool) {
        #if canImport(GavanieMotion)
        engine.prepareMediaSend(id, reduceMotion: reduceMotion)
        #endif
    }

    public func startMediaEntrances() {
        #if canImport(GavanieMotion)
        engine.startMediaEntrances()
        #endif
    }

    public func settleMediaEntrances(reduceMotion: Bool) {
        #if canImport(GavanieMotion)
        engine.settleMediaEntrances(reduceMotion: reduceMotion)
        #endif
    }

    public func beginDelivery(_ id: UUID) {
        #if canImport(GavanieMotion)
        engine.beginOutgoingDelivery(for: id)
        #endif
    }

    public func acknowledge(_ id: UUID, reduceMotion: Bool) {
        #if canImport(GavanieMotion)
        engine.acceptOutgoingDelivery([id], reduceMotion: reduceMotion)
        #endif
    }

    public func removeDelivery(_ id: UUID) {
        #if canImport(GavanieMotion)
        engine.removeOutgoingDelivery(for: id)
        #endif
    }

    public func cancelSend() {
        #if canImport(GavanieMotion)
        engine.cancelAll()
        #endif
    }

    public func editorDidChange() {
        #if canImport(GavanieMotion)
        engine.cancelAfterViewUpdate()
        #endif
    }

    public func endPresentation() {
        #if canImport(GavanieMotion)
        engine.endPresentation()
        #endif
    }

    public func tracksLanding(_ id: UUID) -> Bool {
        #if canImport(GavanieMotion)
        engine.tracksLanding(id)
        #else
        false
        #endif
    }

    public func hidesFormalEmoji(_ id: UUID) -> Bool {
        #if canImport(GavanieMotion)
        engine.hidesFormalEmoji(id)
        #else
        false
        #endif
    }

    public func ownsBubble(_ id: UUID) -> Bool {
        #if canImport(GavanieMotion)
        engine.ownsBubble(id)
        #else
        false
        #endif
    }

    public func hasRetiringTail(_ id: UUID) -> Bool {
        #if canImport(GavanieMotion)
        engine.hasRetiringTail(id)
        #else
        false
        #endif
    }

    public var isScrollingToLatest: Bool {
        #if canImport(GavanieMotion)
        engine.isScrollingToLatest
        #else
        false
        #endif
    }

    public func cancelScrollFollow() {
        #if canImport(GavanieMotion)
        engine.cancelScrollFollow()
        #endif
    }

    public func followLatest(_ position: Binding<ScrollPosition>, force: Bool, animate: Bool, reduceMotion: Bool,
                             atBottom: @escaping () -> Bool) {
        #if canImport(GavanieMotion)
        engine.followLatest(position, force: force, animate: animate, reduceMotion: reduceMotion, atBottom: atBottom)
        #else
        if force || atBottom() { position.wrappedValue.scrollTo(edge: .bottom) }
        #endif
    }

    @ViewBuilder public func transcriptAnchor() -> some View {
        #if canImport(GavanieMotion)
        engine.transcriptAnchor()
        #endif
    }

    @ViewBuilder public func composerAnchor() -> some View {
        #if canImport(GavanieMotion)
        engine.composerAnchor()
        #endif
    }

    @ViewBuilder public func flightOverlay<Content: View>(@ViewBuilder text: @escaping (String) -> Content) -> some View {
        #if canImport(GavanieMotion)
        engine.flightOverlay(text: text)
        #endif
    }

    @ViewBuilder public func composer<Content: View>(
        height: CGFloat, capturedHeight: CGFloat, hasText: Bool, reduceMotion: Bool,
        @ViewBuilder content: @escaping (ChatComposerMotionFrame) -> Content
    ) -> some View {
        #if canImport(GavanieMotion)
        engine.composer(restingHeight: height, capturedHeight: capturedHeight,
                        hasText: hasText, reduceMotion: reduceMotion) { frame in
            content(ChatComposerMotionFrame(
                height: frame.editorHeight, heldText: frame.heldText, heldEmojiSize: frame.heldEmojiSize,
                heldTextOffset: frame.heldTextOffset, sendOpacity: frame.sendOpacity,
                capsuleFill: frame.capsuleFill, capsuleHighlight: frame.capsuleHighlight
            ))
        }
        #else
        GlassEffectContainer(spacing: 4.5) {
            content(ChatComposerMotionFrame(height: height, heldText: nil, heldEmojiSize: nil, heldTextOffset: 0,
                                            sendOpacity: hasText ? 1 : 0,
                                            capsuleFill: Color(red: 0, green: 136 / 255, blue: 1), capsuleHighlight: .clear))
        }
        #endif
    }

    @ViewBuilder public func row<Content: View>(
        id: UUID, baseLineHeight: CGFloat,
        @ViewBuilder content: @escaping (CGFloat) -> Content
    ) -> some View {
        #if canImport(GavanieMotion)
        engine.row(id: id, baseLineHeight: baseLineHeight, content: content)
        #else
        content(1)
        #endif
    }

    @ViewBuilder public func outgoingBubble<Content: View>(
        id: UUID, progress: CGFloat, hasTail: Bool, endsGroup: Bool, @ViewBuilder content: () -> Content
    ) -> some View {
        #if canImport(GavanieMotion)
        engine.animateBubble(id: id, progress: progress, hasTail: hasTail, endsGroup: endsGroup, content: content)
        #else
        content()
        #endif
    }

    @ViewBuilder public func outgoingMedia<Content: View>(
        id: UUID, progress: CGFloat, @ViewBuilder content: () -> Content
    ) -> some View {
        #if canImport(GavanieMotion)
        engine.outgoingMedia(id: id, progress: progress, content: content)
        #else
        content()
        #endif
    }

    @ViewBuilder public func metadata<Label: View>(
        id: UUID, isMedia: Bool, timestamp: String, glass: Glass, laneHeight: CGFloat,
        @ViewBuilder label: @escaping (String) -> Label
    ) -> some View {
        #if canImport(GavanieMotion)
        engine.outgoingMetadata(id: id, endsGroup: true, isMedia: isMedia, timestamp: timestamp,
                                glass: glass, laneHeight: laneHeight, label: label)
        #else
        label(timestamp)
        #endif
    }

    @ViewBuilder public static func removal<Content: View, Notice: View>(
        _ mode: ChatRemovalEvent?, id: UUID, reduceMotion: Bool, dissolvesTextBubble: Bool,
        onCommit: @escaping () -> Void,
        @ViewBuilder notice: () -> Notice, @ViewBuilder content: @escaping (ChatRemovalPresentation) -> Content
    ) -> some View {
        #if canImport(GavanieMotion)
        GavanieMotionEffects.removalRow(mode: mode.map { $0 == .recall ? .recall : .delete },
                                       messageID: id, reduceMotion: reduceMotion,
                                       dissolvesTextBubble: dissolvesTextBubble, onCommit: onCommit, notice: notice) {
            content(ChatRemovalPresentation($0))
        }
        #else
        if mode == .recall {
            notice()
        } else {
            content(ChatRemovalPresentation())
        }
        #endif
    }

    @ViewBuilder public static func swipeRow<Row: View, Actions: View>(
        id: String, revealedID: Binding<String?>, activeID: Binding<String?>, onOpen: @escaping () -> Void,
        @ViewBuilder row: @escaping (CGFloat, Bool, @escaping () -> Void) -> Row,
        @ViewBuilder actions: @escaping (CGFloat) -> Actions
    ) -> some View {
        #if canImport(GavanieMotion)
        GavanieMotionEffects.swipeRow(id: id, revealedID: revealedID, activeID: activeID,
                                     onOpen: onOpen, row: row, actions: actions)
        #else
        row(0, false, onOpen)
            .onTapGesture(perform: onOpen)
        #endif
    }

    public var infoCoversChat: Bool {
        #if canImport(GavanieMotion)
        infoEngine.coversChat
        #else
        fallbackInfoPresented
        #endif
    }

    public var infoIsTransitioning: Bool {
        #if canImport(GavanieMotion)
        infoEngine.isTransitioning
        #else
        false
        #endif
    }

    public func openInfo(source: CGRect, reduceMotion: Bool) {
        #if canImport(GavanieMotion)
        infoEngine.open(source: source, reduceMotion: reduceMotion)
        #else
        fallbackInfoPresented = true
        #endif
    }

    public func closeInfo(source: CGRect, reduceMotion: Bool) {
        #if canImport(GavanieMotion)
        infoEngine.close(source: source, reduceMotion: reduceMotion)
        #else
        fallbackInfoPresented = false
        #endif
    }

    @ViewBuilder public func infoLayer<Avatar: View, Panel: View>(
        source: CGRect, @ViewBuilder avatar: () -> Avatar,
        @ViewBuilder panel: @escaping (Bool, ChatInfoRevealPresentation) -> Panel
    ) -> some View {
        #if canImport(GavanieMotion)
        infoEngine.layer(source: source, avatar: avatar) { presented, renderer in
            panel(presented, ChatInfoRevealPresentation(renderer: renderer))
        }
        #else
        if fallbackInfoPresented { panel(true, ChatInfoRevealPresentation()) }
        #endif
    }

    public static func chatInfoTabAnimation(reduceMotion: Bool) -> Animation? {
        #if canImport(GavanieMotion)
        GavanieMotionEffects.chatInfoTabAnimation(reduceMotion: reduceMotion)
        #else
        nil
        #endif
    }

    @ViewBuilder public static func chatInfoCacheProgress<Content: View>(
        fraction: Double?, stage: ChatInfoCacheStage, hasValidSnapshot: Bool,
        isVisible: Bool, @ViewBuilder content: @escaping (Double) -> Content
    ) -> some View {
        #if canImport(GavanieMotion)
        GavanieMotionEffects.chatInfoCacheProgress(
            fraction: fraction, stage: GavanieChatInfoCacheStage(rawValue: stage.rawValue) ?? .idle,
            hasValidSnapshot: hasValidSnapshot, isVisible: isVisible, content: content
        )
        #else
        content(min(max(fraction ?? 0, 0), 1))
        #endif
    }

    public static func incomingOptics(wallpaper: UIImage, identity: String, wallpaperFrame: CGRect,
                                      bubbleFrame: CGRect, scale: CGFloat) -> UIImage? {
        #if canImport(GavanieMotion)
        GavanieMotionEffects.incomingOptics(wallpaper: wallpaper, identity: identity, wallpaperFrame: wallpaperFrame,
                                           bubbleFrame: bubbleFrame, scale: scale)
        #else
        nil
        #endif
    }

    @ViewBuilder public static func revealStep<Content: View>(reduceMotion: Bool,
                                                              @ViewBuilder content: @escaping () -> Content) -> some View {
        #if canImport(GavanieMotion)
        GavanieMotionEffects.revealStep(reduceMotion: reduceMotion, content: content)
        #else
        content()
        #endif
    }

    @ViewBuilder public static func incomingHandoff<Content: View>(
        width: CGFloat, delivering: Bool, reduceMotion: Bool, preservesGlass: Bool,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        #if canImport(GavanieMotion)
        GavanieMotionEffects.incomingHandoff(width: width, delivering: delivering, reduceMotion: reduceMotion,
                                            preservesGlass: preservesGlass, content: content)
        #else
        if delivering { content() }
        #endif
    }
}
#endif

#if os(iOS)
extension GavanieMotionProvider {
    @ViewBuilder public static func loading(glass: Glass?, dark: Bool, reduceMotion: Bool) -> some View {
        #if canImport(GavanieMotion)
        GavanieMotionEffects.incomingLoading(glass: glass, dark: dark, reduceMotion: reduceMotion)
        #else
        Image(systemName: "ellipsis")
            .frame(width: 68, height: 40)
            .glassEffect(glass ?? .regular)
        #endif
    }

    @ViewBuilder public static func thoughtClock<Icon: View>(running: Bool, @ViewBuilder icon: () -> Icon) -> some View {
        #if canImport(GavanieMotion)
        GavanieMotionEffects.thoughtClock(running: running, icon: icon)
        #else
        icon()
        #endif
    }
}
#endif

#if os(iOS)
@MainActor
public struct ChatRemovalPresentation {
    #if canImport(GavanieMotion)
    private var frame: GavanieRemovalPresentation?
    fileprivate init(_ frame: GavanieRemovalPresentation) { self.frame = frame }
    #endif

    public init() {}

    public var metadataOpacity: Double {
        #if canImport(GavanieMotion)
        frame?.metadataOpacity ?? 1
        #else
        1
        #endif
    }

    @ViewBuilder public func bubble<Content: View>(tailOutset: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        #if canImport(GavanieMotion)
        if let frame { frame.bubble(tailOutset: tailOutset, content: content) }
        else { content() }
        #else
        content()
        #endif
    }
}

public enum ChatDockSurface: Equatable {
    case idle, keyboard, attachments, stickers, photos

    #if canImport(GavanieMotion)
    fileprivate var engineValue: GavanieDockSurface {
        switch self {
        case .idle: .idle
        case .keyboard: .keyboard
        case .attachments: .attachments
        case .stickers: .stickers
        case .photos: .photos
        }
    }

    fileprivate init(_ value: GavanieDockSurface) {
        switch value {
        case .idle: self = .idle
        case .keyboard: self = .keyboard
        case .attachments: self = .attachments
        case .stickers: self = .stickers
        case .photos: self = .photos
        @unknown default: self = .idle
        }
    }
    #endif
}

extension GavanieMotionProvider {
    public var composerProgress: CGFloat? {
        #if canImport(GavanieMotion)
        engine.composerProgress
        #else
        nil
        #endif
    }

    public func availableEditorHeight(dockBottom: CGFloat?, headerBottom: CGFloat?) -> CGFloat? {
        #if canImport(GavanieMotion)
        if let dockBottom, let headerBottom {
            return engine.availableEditorHeight(dockBottom: dockBottom, headerBottom: headerBottom)
        }
        #endif
        return nil
    }

    public func recordDockFrame(height: CGFloat, bottomClearance: CGFloat, bottomInWindow: CGFloat) {
        #if canImport(GavanieMotion)
        engine.recordDockFrame(height: height, bottomClearance: bottomClearance, bottomInWindow: bottomInWindow)
        #endif
    }

    @ViewBuilder public func transcriptPresentation<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        #if canImport(GavanieMotion)
        engine.transcriptPresentation(content: content)
        #else
        content().padding(.bottom, 14)
        #endif
    }

    @ViewBuilder public static func nativeDock<Composer: View, Panel: View, Revision: Equatable>(
        surface: ChatDockSurface, revision: Revision, reduceMotion: Bool,
        onFrame: @escaping (_ height: CGFloat, _ bottomClearance: CGFloat, _ bottomInWindow: CGFloat, _ moving: Bool) -> Void,
        @ViewBuilder composer: () -> Composer,
        @ViewBuilder panel: @escaping (ChatDockSurface, CGFloat, UUID) -> Panel
    ) -> some View {
        #if canImport(GavanieMotion)
        GavanieMotionEffects.dock(surface: surface.engineValue, revision: revision, reduceMotion: reduceMotion,
                                 onFrame: onFrame, composer: composer) { surface, inset, session in
            panel(ChatDockSurface(surface), inset, session)
        }
        #endif
    }
}
#endif

#if os(iOS)
extension GavanieMotionProvider {
    @ViewBuilder public static func photoDeck<Card: View>(
        ids: [UUID], size: CGSize, onOpen: @escaping (Int) -> Void,
        @ViewBuilder card: @escaping (Int, CGSize) -> Card
    ) -> some View {
        #if canImport(GavanieMotion)
        GavanieMotionEffects.photoDeck(ids: ids, size: size, onOpen: onOpen, card: card)
        #endif
    }
}
#endif
