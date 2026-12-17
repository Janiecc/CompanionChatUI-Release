// CompanionChatUI © 2026 Janiecc.
// Source-available under LICENSE. Provenance marker: CCUI-JANIECC-2026-A17.

import ChatMotion
import PhotosUI
import SwiftUI

struct ChatWindowView: View {
    let conversation: ChatConversationPreview
    let source: any ChatDataSource
    let motion: any ChatMotionProviding

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.calendar) private var calendar
    @Environment(\.scenePhase) private var scenePhase
    @ObservedObject private var appearance = ChatAppearanceStore.shared
    @ObservedObject private var glass = ChatGlassSettings.shared
    @StateObject private var advancedMotion = GavanieMotionProvider()
    @StateObject private var photoModel = ChatPhotoPickerModel()
    @State private var surface: ChatWindowInputState.Surface = .idle
    @State private var editorHeight: CGFloat = 22
    @State private var editorHasMarkedText = false
    @State private var scrollPosition = ScrollPosition(edge: .bottom)
    @State private var isAtBottom = true
    @State private var showsFullPhotoPicker = false
    @State private var photoViewer: ChatPhotoViewerRequest?
    @State private var notice: String?
    @State private var pendingDeletion: ChatMessagePreview?
    @State private var removal: ChatRemovalRequest?
    @State private var processDetail: ChatProcessRequest?
    @State private var capturedEditorHeight: CGFloat = 22
    @State private var settledDockHeight: CGFloat = 54
    @State private var dockBottomInWindow: CGFloat?
    @State private var headerBottom: CGFloat?
    @Namespace private var composerGlass
    @State private var infoAvatarFrame: CGRect = .zero

    private struct DockRevision: Equatable {
        let draft: String
        let quote: ChatQuoteDraft?
        let height: CGFloat
        let availableHeight: CGFloat
        let flight: UUID?
        let progress: CGFloat?
        let capturedEditorHeight: CGFloat
        let mode: ChatSendGlassMode
        let lightTint: Double
        let darkTint: Double
        let scene: ChatWallpaperScene
        let reduceMotion: Bool
    }

    private var dockSurface: ChatDockSurface {
        switch surface {
        case .idle: .idle
        case .keyboard: .keyboard
        case .attachments: .attachments
        case .stickers: .stickers
        case .photos: .photos
        }
    }

    private var keyboardRegion: SafeAreaRegions {
        GavanieMotionProvider.isAdvancedAvailable ? .keyboard : []
    }

    private struct WallpaperAnalysis: Equatable {
        let wallpaper: ChatWallpaperID
        let url: URL
        let aspectRatio: CGFloat
    }

    private var wallpaperAnalysis: WallpaperAnalysis? {
        guard let url = appearance.wallpaperURL(for: wallpaper),
              let aspectRatio = ChatWallpaperBrightness.aspectRatio(of: wallpaperSize) else { return nil }
        return WallpaperAnalysis(wallpaper: wallpaper, url: url, aspectRatio: aspectRatio)
    }

    @State private var wallpaperSize: CGSize = .zero
    @State private var wallpaperFrame: CGRect = .zero


    private var wallpaper: ChatWallpaperID { appearance.selection ?? .lightBlue }
    private var draft: Binding<String> {
        Binding(get: { source.draft(for: conversation.id) },
                set: { source.setDraft($0, for: conversation.id) })
    }
    private var quote: ChatQuoteDraft? { source.quote(for: conversation.id) }
    private var canSend: Bool {
        !editorHasMarkedText && !draft.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
    private var messages: [ChatMessagePreview] {
        ChatMessagePreview.transcriptPresentation(source.transcript(for: conversation.id), calendar: calendar)
    }

    var body: some View {
        GeometryReader { geometry in
            let aspectRatio = ChatWallpaperBrightness.aspectRatio(of: geometry.size)
            let scene = appearance.scene(for: wallpaper, viewportAspectRatio: aspectRatio)
            let wallpaperImage = ChatAppearanceImages.artwork(for: wallpaper, in: appearance)
            ZStack {
                ChatWallpaperView(scene: scene)
                    .environment(\.chatWallpaperArtwork, wallpaperImage)
                    .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { wallpaperFrame = $0 }
                    .ignoresSafeArea()

                ScrollView {
                    advancedMotion.transcriptPresentation {
                        ChatTranscript(messages: messages, width: geometry.size.width, scene: scene,
                                       transition: motion.transition(for: .message, reduceMotion: reduceMotion),
                                       calendar: calendar, quoteText: resolveQuote,
                                       onOpenPhotos: { photoViewer = $0 }, onMenu: perform,
                                       onProcessDetail: { processDetail = $0 },
                                       activeTurns: source.activeTurns(in: conversation.id),
                                       motion: advancedMotion,
                                       removal: removal, onRemove: commitRemoval)
                            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { frame in
                                advancedMotion.recordTranscriptBottom(frame.maxY)
                            }
                    }
                        .contentShape(Rectangle())
                        .onTapGesture { setSurface(.idle) }
                }
                .background { advancedMotion.transcriptAnchor() }
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { advancedMotion.recordTranscript($0) }
                .overlay {
                    advancedMotion.flightOverlay { text in
                        Text(text)
                            .font(.chatPingFang(16, relativeTo: .body))
                            .foregroundStyle(.white)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.leading, 19)
                            .padding(.trailing, 18)
                            .padding(.vertical, 9)
                    }
                }
                .scrollPosition($scrollPosition)
                .defaultScrollAnchor(.bottom, for: .initialOffset)
                .defaultScrollAnchor(.top, for: .alignment)
                .defaultScrollAnchor(isAtBottom && !advancedMotion.isScrollingToLatest ? .bottom : nil, for: .sizeChanges)
                .scrollEdgeEffectStyle(.soft, for: .top)
                .onScrollPhaseChange { _, phase in
                    if phase == .interacting {
                        advancedMotion.cancelScrollFollow()
                        advancedMotion.cancelSend()
                    }
                }
                .scrollDisabled(advancedMotion.infoCoversChat)
                .scrollDismissesKeyboard(.interactively)
                .onScrollGeometryChange(for: Bool.self) { value in
                    value.visibleRect.maxY >= value.contentSize.height - 1
                } action: { _, atBottom in
                    isAtBottom = atBottom
                }
                .safeAreaBar(edge: .top, spacing: 18) {
                    header(scene: scene)
                        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) {
                            advancedMotion.recordHeader($0)
                            headerBottom = $0.maxY + 18
                        }
                }
                .safeAreaInset(edge: .bottom, spacing: 0) {
                    if !GavanieMotionProvider.isAdvancedAvailable {
                        VStack(spacing: 0) {
                            inputArea(scene: scene, viewport: geometry.size)
                            inputPanel(dockSurface, bottomInset: 0, photoSession: nil, scene: scene, viewport: geometry.size)
                                .transition(motion.transition(for: .panel, reduceMotion: reduceMotion))
                        }
                    }
                }
                .overlay {
                    if GavanieMotionProvider.isAdvancedAvailable {
                        let revision = DockRevision(
                            draft: draft.wrappedValue, quote: quote, height: editorHeight,
                            availableHeight: availableEditorHeight(in: geometry.size),
                            flight: advancedMotion.activeMessageID, progress: advancedMotion.composerProgress,
                            capturedEditorHeight: capturedEditorHeight, mode: glass.sendGlassMode,
                            lightTint: glass.lightTint, darkTint: glass.darkTint, scene: scene,
                            reduceMotion: reduceMotion
                        )
                        GavanieMotionProvider.nativeDock(surface: dockSurface, revision: revision, reduceMotion: reduceMotion,
                                                       onFrame: recordDock) {
                            inputArea(scene: scene, viewport: geometry.size)
                        } panel: { displayed, inset, photoSession in
                            inputPanel(displayed, bottomInset: inset, photoSession: photoSession, scene: scene, viewport: nil)
                        }
                    }
                }
                .ignoresSafeArea(keyboardRegion, edges: .bottom)
            }
            .accessibilityHidden(advancedMotion.infoCoversChat)
            .allowsHitTesting(!advancedMotion.infoCoversChat)
            .overlay {
                advancedMotion.infoLayer(source: infoAvatarFrame) {
                    ChatWindowAvatar(participant: .assistant, size: ChatInfoLayout.avatarSize)
                } panel: { presented, reveal in
                    ChatInfoView(appearance: appearance, wallpaper: wallpaper, scene: scene,
                                 wallpaperViewport: geometry.size, data: source.info(for: conversation.id),
                                 isPagePresented: presented, reveal: reveal,
                                 onCacheVisible: { await source.refreshInfoCache(for: conversation.id) },
                                 onSelectModel: { source.selectModel($0) }, onClose: closeInfo, motion: motion)
                }
            }
            .coordinateSpace(name: "chat.info.entrance")
            .environment(\.chatWallpaperArtwork, wallpaperImage)
            .environment(\.chatWallpaperFrame, wallpaperFrame)
            .environment(\.colorScheme, scene == .deepBlue ? .dark : .light)
            .preferredColorScheme(scene == .deepBlue ? .dark : .light)
            .onGeometryChange(for: CGSize.self, of: { $0.size }) { wallpaperSize = $0 }
            .task(id: wallpaperAnalysis) {
                guard let analysis = wallpaperAnalysis,
                      appearance.needsWallpaperAnalysis(for: analysis.wallpaper, viewportAspectRatio: analysis.aspectRatio)
                else { return }
                let brightness = await Task.detached(priority: .utility) { [url = analysis.url, ratio = analysis.aspectRatio] in
                    guard let data = try? Data(contentsOf: url) else { return nil as ChatWallpaperBrightness? }
                    return ChatWallpaperBrightness.analyze(data, viewportAspectRatio: ratio)
                }.value
                if !Task.isCancelled, let brightness {
                    try? appearance.recordWallpaperBrightness(brightness, for: analysis.wallpaper)
                }
            }
        }
        .onAppear {
            photoModel.onSend = { photos in
                guard !photos.isEmpty else { return }
                let id = UUID()
                advancedMotion.prepareMediaSend(id, reduceMotion: reduceMotion)
                advancedMotion.beginDelivery(id)
                source.sendPhotos(photos, in: conversation.id, messageID: id)
                setSurface(.idle)
                scrollPosition.scrollTo(edge: .bottom)
            }
        }
        .onDisappear {
            photoModel.setActive(false)
            photoModel.onSend = nil
            if let removal { commitRemoval(removal) }
            let lastFlight = advancedMotion.activeMessageID
            advancedMotion.endPresentation()
            if let lastFlight { source.sendAnimationFinished(lastFlight, in: conversation.id) }
        }
        // Only the transcript's native dock manages its own keyboard inset.
        .ignoresSafeArea(advancedMotion.infoCoversChat ? [] : keyboardRegion, edges: .bottom)
        .onChange(of: settledDockHeight) { _, _ in
            if isAtBottom, !advancedMotion.isScrollingToLatest, advancedMotion.activeMessageID == nil {
                followLatest(force: true)
            }
        }
        .onChange(of: reduceMotion) { _, enabled in
            if enabled {
                advancedMotion.cancelSend()
                advancedMotion.settleMediaEntrances(reduceMotion: true)
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                advancedMotion.cancelSend()
                advancedMotion.settleMediaEntrances(reduceMotion: reduceMotion)
            }
        }
        .onChange(of: messages.filter { $0.role == .user }.last?.id) { _, id in
            if let id {
                advancedMotion.startMediaEntrances()
                advancedMotion.startSend(id)
            }
        }
        .onChange(of: advancedMotion.activeMessageID) { previous, current in
            if let previous, previous != current {
                source.sendAnimationFinished(previous, in: conversation.id)
            }
        }
        .onChange(of: source.acknowledgedMessages(in: conversation.id)) { previous, current in
            for id in current.subtracting(previous) { advancedMotion.acknowledge(id, reduceMotion: reduceMotion) }
        }
        .onChange(of: surface) { _, next in
            if next == .keyboard { followLatest(animate: true) }
        }
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(item: $photoViewer) { ChatPhotoViewer(request: $0) }
        .sheet(item: $processDetail) { ChatProcessDetail(request: $0, source: source, conversationID: conversation.id) }
        .sheet(isPresented: $showsFullPhotoPicker) {
            ChatAllPhotosPicker { results in
                showsFullPhotoPicker = false
                if !results.isEmpty { photoModel.send(results) }
            }
            .ignoresSafeArea()
        }
        .alert("Chat", isPresented: Binding(get: { notice != nil }, set: { if !$0 { notice = nil } })) {
            Button("好", role: .cancel) {}
        } message: {
            Text(notice ?? "")
        }
        .confirmationDialog("删除这条消息？", isPresented: Binding(
            get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }
        ), titleVisibility: .visible, presenting: pendingDeletion) { message in
            Button("删除", role: .destructive) {
                remove(.delete, message: message)
            }
            Button("取消", role: .cancel) {}
        }
        .accessibilityIdentifier("chat.window.\(conversation.id)")
    }

    private func header(scene: ChatWallpaperScene) -> some View {
        ZStack(alignment: .top) {
            HStack {
                ChatWindowGlassButton(symbol: "chevron.left", label: "返回 Chat", size: 50,
                                     glass: glass.tintedGlass(for: scene), iconColor: scene.wallpaperForeground) {
                    setSurface(.idle)
                    dismiss()
                }
                .accessibilityIdentifier("chat.window.back")
                Spacer()
                ChatWindowGlassButton(symbol: "phone", label: "语音通话", size: 50,
                                     glass: glass.tintedGlass(for: scene), iconColor: scene.wallpaperForeground) {
                    notice = "本地 Demo 不支持语音通话。"
                }
            }
            .padding(.top, 9)

            VStack(spacing: -6) {
                Button(action: openInfo) {
                    ChatWindowAvatar(participant: .assistant, size: ChatInfoLayout.avatarSize)
                }
                .buttonStyle(.plain)
                .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named("chat.info.entrance")) }) { infoAvatarFrame = $0 }
                .opacity(advancedMotion.infoIsTransitioning ? 0 : 1)
                .animation(nil, value: advancedMotion.infoIsTransitioning)
                .accessibilityHidden(true)
                .zIndex(1)
                Button(action: openInfo) {
                    ChatWindowName(name: ChatParticipantPreview.assistant.name, scene: scene, showsChevron: true)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Companion 信息")
                .accessibilityIdentifier("chat.window.info")
            }
        }
        .padding(.horizontal, 16)
    }

    private func availableEditorHeight(in viewport: CGSize) -> CGFloat {
        advancedMotion.availableEditorHeight(dockBottom: dockBottomInWindow, headerBottom: headerBottom)
            ?? max(22, viewport.height - 210)
    }

    private func recordDock(_ height: CGFloat, _ bottomClearance: CGFloat, _ bottom: CGFloat, _ moving: Bool) {
        withAnimation(nil) {
            advancedMotion.recordDockFrame(height: height, bottomClearance: bottomClearance, bottomInWindow: bottom)
            if dockBottomInWindow != bottom { dockBottomInWindow = bottom }
            if !moving { settledDockHeight = height }
        }
    }

    private func inputArea(scene: ChatWallpaperScene, viewport: CGSize) -> some View {
        let availableHeight = availableEditorHeight(in: viewport)
        return VStack(spacing: 6) {
            if let quote { composerQuoteBar(quote, scene: scene) }
            advancedMotion.composer(height: min(editorHeight, availableHeight),
                                    capturedHeight: capturedEditorHeight, hasText: !draft.wrappedValue.isEmpty,
                                    reduceMotion: reduceMotion) { frame in
                HStack(alignment: .bottom, spacing: 3) {
                    ChatWindowGlassButton(symbol: "plus", label: "附件面板",
                                         glass: glass.sendGlass(for: scene), glassNamespace: composerGlass,
                                         glassID: "chat.plus", iconColor: scene.wallpaperForeground) {
                        setSurface(surface == .attachments ? .idle : .attachments)
                    }
                    .accessibilityIdentifier("chat.window.attach")
                    composer(scene: scene, availableHeight: availableHeight, frame: frame)
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 10)
        .padding(.vertical, GavanieMotionProvider.isAdvancedAvailable ? 2 : 0)
    }

    @ViewBuilder private func inputPanel(_ displayed: ChatDockSurface, bottomInset: CGFloat, photoSession: UUID?,
                                        scene: ChatWallpaperScene, viewport: CGSize?) -> some View {
        switch displayed {
        case .attachments:
            ChatAttachmentPanel(bottomInset: bottomInset, scene: scene) { action in
                if action == .photo { setSurface(.photos) }
                else { notice = action.unavailableMessage }
            }
        case .stickers:
            ChatStickerPanel(bottomInset: bottomInset, scene: scene, onSelect: sendSticker)
        case .photos:
            ChatPhotoPickerPanel(model: photoModel, bottomInset: bottomInset) { showsFullPhotoPicker = true }
                .id(photoSession)
                .frame(height: viewport.map { ChatPhotoPanelGeometry.halfHeight(safeHeight: $0.height,
                                                                                 composerHeight: editorHeight + 36) })
                .accessibilityIdentifier("chat.photos")
        case .idle, .keyboard:
            EmptyView()
        }
    }

    private func composer(scene: ChatWallpaperScene, availableHeight: CGFloat, frame: ChatComposerMotionFrame) -> some View {
        let emoji = quote == nil ? ChatLargeEmojiPresentation.classify(draft.wrappedValue) : nil
        let hasText = !draft.wrappedValue.isEmpty
        return HStack(alignment: .bottom, spacing: 4) {
            ChatComposerEditor(
                text: draft, surface: Binding(get: { surface }, set: setSurface),
                availableHeight: availableHeight, largeEmojiPointSize: emoji?.pointSize, scene: scene,
                onNativeView: { advancedMotion.attachEditor($0) },
                onHeightChange: { editorHeight = $0 },
                onUserEdit: { _, composing in
                    editorHasMarkedText = composing
                    advancedMotion.editorDidChange()
                }
            )
            .frame(height: frame.height)
            .clipped()
            .overlay(alignment: .topLeading) {
                if let heldText = frame.heldText {
                    Text(heldText)
                        .font(frame.heldEmojiSize.map { .system(size: $0) } ?? .chatPingFang(16, relativeTo: .body))
                        .foregroundStyle(scene.wallpaperForeground)
                        .lineLimit(1)
                        .offset(y: frame.heldTextOffset)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                } else if !hasText {
                    Text("说点什么")
                        .font(.chatPingFang(16, relativeTo: .body))
                        .foregroundStyle(scene.wallpaperForeground.opacity(0.3))
                        .allowsHitTesting(false)
                }
            }
            .padding(.leading, 16)
            .padding(.vertical, 9)
            .accessibilityIdentifier("chat.window.draft")

            Button {
                if hasText { send() }
                else { setSurface(surface == .stickers ? .idle : .stickers) }
            } label: {
                ZStack {
                    Image(systemName: "face.smiling")
                        .font(.system(size: 18))
                        .foregroundStyle(scene.wallpaperForeground.opacity(0.30))
                        .opacity(1 - frame.sendOpacity)
                    Image(systemName: "arrow.up")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 24)
                        .background {
                            Capsule()
                                .fill(frame.capsuleFill)
                                .overlay {
                                    Capsule().fill(.radialGradient(
                                        colors: [frame.capsuleHighlight, .clear],
                                        center: .topTrailing, startRadius: 0, endRadius: 29
                                    ))
                                }
                        }
                        .opacity(frame.sendOpacity)
                }
                .frame(width: 36, height: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(hasText && !canSend)
            .accessibilityLabel(hasText ? "发送 Mock 消息" : "贴纸面板")
            .accessibilityIdentifier("chat.window.sendOrSticker")
        }
        .padding(.trailing, 9)
        .frame(minHeight: 40)
        .glassEffect(glass.sendGlass(for: scene).interactive(), in: .rect(cornerRadius: 22))
        .glassEffectID("chat.composer", in: composerGlass)
        .background { advancedMotion.composerAnchor() }
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { advancedMotion.recordComposer($0) }
    }

    private func composerQuoteBar(_ quote: ChatQuoteDraft, scene: ChatWallpaperScene) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(quote.authorName)
                    .font(.chatPingFang(12, weight: .medium, relativeTo: .caption))
                    .lineLimit(1)
                Text(resolvedText(quote.messageID, snapshot: quote.text, in: conversation.id))
                    .font(.chatPingFang(12, relativeTo: .caption))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Button {
                source.setQuote(nil, for: conversation.id)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(.secondary.opacity(0.15)))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("取消引用")
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 7)
        .foregroundStyle(scene.wallpaperForeground)
        .glassEffect(glass.tintedGlass(for: scene, interactive: true), in: .rect(cornerRadius: 14))
        .accessibilityIdentifier("chat.window.quotePreview")
    }

    private func resolveQuote(_ quote: ChatQuoteInfo, conversationID: String) -> String {
        resolvedText(quote.messageID, snapshot: quote.snapshot, in: conversationID)
    }

    private func resolvedText(_ messageID: UUID, snapshot: String, in id: String) -> String {
        guard let target = source.transcript(for: id).first(where: { $0.id == messageID }) else { return "引用的消息已删除" }
        return target.isRecallNotice ? "原消息已撤回" : snapshot
    }

    private func perform(_ action: ChatMessageAction, _ message: ChatMessagePreview) {
        switch action {
        case .copy:
            UIPasteboard.general.string = message.text
        case .quote:
            let assistant = message.role == .assistant
            source.setQuote(ChatQuoteDraft(messageID: message.id, text: message.text,
                                          authorName: assistant ? ChatParticipantPreview.assistant.name : ChatParticipantPreview.user.name,
                                          isAssistant: assistant), for: conversation.id)
            setSurface(.keyboard)
        case .recall:
            remove(.recall, message: message)
        case .delete:
            pendingDeletion = message
        }
    }

    private func send() {
        guard canSend else { return }
        let id = UUID()
        let date = Date.now
        let text = draft.wrappedValue
        let emoji = quote == nil ? ChatLargeEmojiPresentation.classify(text) : nil
        let outgoing = ChatMessagePreview(id: id, conversationID: conversation.id, role: .user, text: text, sentAt: date)
        let previousTail = source.transcript(for: conversation.id).last.flatMap { previous in
            !previous.isRecallNotice && !previous.isPhotoMessage && !previous.isStickerMessage
                && !ChatMessagePreview.startsNewGroup(outgoing, after: previous, calendar: calendar) ? previous.id : nil
        }
        capturedEditorHeight = editorHeight
        let previousFlight = advancedMotion.activeMessageID
        advancedMotion.prepareSend(id: id, text: text, emojiSize: emoji?.pointSize,
                                   retiringTailOf: previousTail, restingEditorHeight: editorHeight, reduceMotion: reduceMotion)
        let activeFlight = advancedMotion.activeMessageID
        advancedMotion.beginDelivery(id)
        withAnimation(motion.animation(for: .message, reduceMotion: reduceMotion)) {
            source.sendText(in: conversation.id, messageID: id, at: date, waitsForAnimation: activeFlight == id)
            followLatest(force: true)
        }
        if let previousFlight, previousFlight != activeFlight {
            source.sendAnimationFinished(previousFlight, in: conversation.id)
        }
    }

    private func followLatest(force: Bool = false, animate: Bool = false) {
        advancedMotion.followLatest($scrollPosition, force: force, animate: animate,
                                    reduceMotion: reduceMotion, atBottom: { isAtBottom })
    }

    private func remove(_ event: ChatRemovalEvent, message: ChatMessagePreview) {
        guard removal == nil else { return }
        let request = ChatRemovalRequest(event: event, message: message)
        removal = request
        if !GavanieMotionProvider.isAdvancedAvailable { commitRemoval(request) }
    }

    private func commitRemoval(_ request: ChatRemovalRequest) {
        guard removal?.message.id == request.message.id else { return }
        advancedMotion.removeDelivery(request.message.id)
        switch request.event {
        case .recall: source.recall(request.message)
        case .delete: source.delete(request.message)
        }
        removal = nil
    }

    private func sendSticker(_ sticker: ChatSticker) {
        guard let copy = ChatStickerStore.shared.messageCopy(of: sticker) else {
            notice = "无法发送此贴纸。"
            return
        }
        let id = UUID()
        advancedMotion.prepareMediaSend(id, reduceMotion: reduceMotion)
        advancedMotion.beginDelivery(id)
        withAnimation(motion.animation(for: .message, reduceMotion: reduceMotion)) {
            source.sendSticker(copy, in: conversation.id, messageID: id)
            scrollPosition.scrollTo(edge: .bottom)
        }
    }

    private func setSurface(_ next: ChatWindowInputState.Surface) {
        guard next != surface else { return }
        if next != .keyboard { editorHasMarkedText = false }
        photoModel.setActive(next == .photos)
        withAnimation(motion.animation(for: .panel, reduceMotion: reduceMotion)) { surface = next }
    }

    private func openInfo() {
        guard !advancedMotion.infoCoversChat else { return }
        setSurface(.idle)
        advancedMotion.openInfo(source: infoAvatarFrame, reduceMotion: reduceMotion)
    }

    private func closeInfo() {
        advancedMotion.closeInfo(source: infoAvatarFrame, reduceMotion: reduceMotion)
    }
}

private struct ChatAllPhotosPicker: UIViewControllerRepresentable {
    let onPick: ([PHPickerResult]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }

    func makeUIViewController(context: Context) -> PHPickerViewController {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 20
        configuration.selection = .ordered
        configuration.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ controller: PHPickerViewController, context: Context) {}

    final class Coordinator: NSObject, PHPickerViewControllerDelegate {
        let onPick: ([PHPickerResult]) -> Void
        init(onPick: @escaping ([PHPickerResult]) -> Void) { self.onPick = onPick }

        func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
            onPick(results)
        }
    }
}
