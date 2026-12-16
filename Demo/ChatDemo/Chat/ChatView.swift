import ChatMotion
import SwiftUI

struct ChatView: View {
    let source: any ChatDataSource
    let motion: any ChatMotionProviding

    @State private var revealedID: String?
    @State private var activeSwipeID: String?
    @State private var path: [ChatConversationPreview.ID] = []
    @State private var showsSettings = false
    @State private var pendingDeletion: ChatConversationPreview?
    @State private var pendingRename: ChatConversationPreview?
    @State private var renameText = ""

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    header
                        .padding(.bottom, 30)

                    if source.conversations.isEmpty {
                        ContentUnavailableView("暂无会话", systemImage: "ellipsis.message",
                                               description: Text("会话将在这里显示。"))
                            .frame(maxWidth: .infinity)
                    } else {
                        LazyVStack(spacing: 0) {
                            ForEach(source.conversations) { conversation in
                                row(conversation)
                            }
                        }
                    }
                }
                .padding(.horizontal, ChatMetrics.Spacing.l)
                .padding(.top, 40)
                .padding(.bottom, ChatMetrics.Spacing.xxl)
            }
            .background(Color(uiColor: .systemBackground))
            .simultaneousGesture(TapGesture().onEnded {
                if activeSwipeID == nil { revealedID = nil }
            })
            .onScrollPhaseChange { _, phase in
                if phase == .interacting, activeSwipeID == nil { revealedID = nil }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: ChatConversationPreview.ID.self) { id in
                if let conversation = source.conversations.first(where: { $0.id == id }) {
                    ChatWindowView(conversation: conversation, source: source, motion: motion)
                }
            }
            .navigationDestination(isPresented: $showsSettings) { ChatSettingsView() }
            .confirmationDialog("删除这条会话？", isPresented: Binding(
                get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }
            ), titleVisibility: .visible, presenting: pendingDeletion) { conversation in
                Button("删除", role: .destructive) { source.deleteConversation(conversation.id) }
                Button("取消", role: .cancel) {}
            } message: { _ in
                Text("删除后无法恢复。")
            }
            .alert("重命名", isPresented: Binding(
                get: { pendingRename != nil }, set: { if !$0 { pendingRename = nil } }
            ), presenting: pendingRename) { conversation in
                TextField("会话标题", text: $renameText)
                Button("保存") { source.rename(conversation.id, to: renameText) }
                Button("取消", role: .cancel) {}
            }
        }
    }

    private var header: some View {
        HStack {
            Text("Chat")
                .font(.chatPingFang(35, weight: .semibold, relativeTo: .largeTitle))
                .foregroundStyle(Color.primary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: ChatMetrics.Spacing.m)
            Menu {
                Button("发起新对话", systemImage: "bubble.and.pencil") {
                    openConversation(source.createConversation())
                }
                Divider()
                Button("Chat设置", systemImage: "gearshape") { showsSettings = true }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17))
                    .foregroundStyle(Color.primary)
                    .frame(width: 48, height: 48)
                    .glassEffect()
            }
            .buttonStyle(.plain)
            .accessibilityLabel("更多")
            .accessibilityIdentifier("chat.more")
        }
    }

    private func row(_ conversation: ChatConversationPreview) -> some View {
        GavanieMotionProvider.swipeRow(id: conversation.id, revealedID: $revealedID, activeID: $activeSwipeID,
                                      onOpen: { openConversation(conversation.id) }) { inset, editing, activate in
            ChatConversationRow(conversation: conversation, timestampTrailingInset: inset)
                .padding(.top, 17)
                .padding(.bottom, 11)
                .overlay(alignment: .bottom) {
                    Color(uiColor: .systemGray6)
                        .frame(height: 1)
                        .padding(.leading, 74)
                        .opacity(!editing && !hiddenSeparators.contains(conversation.id) ? 1 : 0)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .accessibilityElement(children: .ignore)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { activate() }
                .accessibilityLabel("\(conversation.title)，\(conversation.lastMessagePreview)，\(conversation.timestampDisplay)")
                .accessibilityHint(revealedID == conversation.id ? "关闭会话操作" : "打开本地 Mock 会话")
                .accessibilityIdentifier("chat.conversation.\(conversation.id)")
                .accessibilityAction(named: "删除") { pendingDeletion = conversation }
                .contextMenu {
                    Button(conversation.isPinned ? "取消置顶" : "置顶", systemImage: "pin") {
                        source.togglePinned(conversation.id)
                    }
                    Button(conversation.isMuted ? "取消静音" : "静音", systemImage: "bell.slash") {
                        source.toggleMuted(conversation.id)
                    }
                    Button(conversation.hasUnread ? "标记为已读" : "标记为未读", systemImage: "envelope") {
                        source.toggleUnread(conversation.id)
                    }
                    Button("重命名", systemImage: "pencil") {
                        renameText = conversation.title
                        pendingRename = conversation
                    }
                    Button("删除", systemImage: "trash", role: .destructive) { pendingDeletion = conversation }
                } preview: {
                    ChatTranscriptPreview(messages: source.transcript(for: conversation.id))
                        .frame(width: 320, height: 450)
                }
        } actions: { revealProgress in
            HStack(spacing: 9) {
                swipeAction("删除", symbol: "trash", color: .red) { pendingDeletion = conversation }
                swipeAction(conversation.isMuted ? "取消勿扰" : "勿扰",
                            symbol: conversation.isMuted ? "bell" : "bell.slash", color: .chatInfoAccent) {
                    source.toggleMuted(conversation.id)
                    revealedID = nil
                }
            }
            .scaleEffect(revealProgress)
        }
    }

    private var hiddenSeparators: Set<String> {
        guard let editing = activeSwipeID ?? revealedID,
              let index = source.conversations.firstIndex(where: { $0.id == editing }) else { return [] }
        var ids: Set<String> = [editing]
        if index > 0 { ids.insert(source.conversations[index - 1].id) }
        return ids
    }

    private func swipeAction(_ title: String, symbol: String, color: Color,
                             perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 17))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(color, in: Circle())
                Text(title)
                    .font(.chatPingFang(14, relativeTo: .subheadline))
                    .foregroundStyle(Color(uiColor: .systemGray2))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(minWidth: 56, minHeight: 64)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func openConversation(_ id: ChatConversationPreview.ID) {
        if source.open(id) {
            revealedID = nil
            path.append(id)
        }
    }
}

private struct ChatTranscriptPreview: View {
    let messages: [ChatMessagePreview]
    @ObservedObject private var appearance = ChatAppearanceStore.shared

    var body: some View {
        GeometryReader { geometry in
            let wallpaper = appearance.selection ?? .lightBlue
            let scene = appearance.scene(for: wallpaper)
            ChatWallpaperView(scene: scene)
                .environment(\.chatWallpaperArtwork, ChatAppearanceImages.artwork(for: wallpaper, in: appearance))
                .overlay(alignment: .top) {
                    ChatTranscript(messages: Array(messages.suffix(6)), width: geometry.size.width,
                                   scene: scene, transition: .identity)
                        .padding(.top, 14)
                }
                .clipped()
        }
        .accessibilityHidden(true)
    }
}

struct ChatConversationRow: View {
    let conversation: ChatConversationPreview
    var timestampTrailingInset: CGFloat = 0
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        HStack(alignment: .top, spacing: 17) {
            avatar
            VStack(alignment: .leading, spacing: 7) {
                if dynamicTypeSize.isAccessibilitySize {
                    // At large accessibility sizes, keep the date readable
                    // without forcing it beyond the available row width.
                    VStack(alignment: .leading, spacing: ChatMetrics.Spacing.xs) {
                        title
                        timestamp
                    }
                } else {
                    HStack(alignment: .firstTextBaseline, spacing: ChatMetrics.Spacing.m) {
                        title
                        Spacer(minLength: 0)
                        timestamp
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                HStack(spacing: ChatMetrics.Spacing.m) {
                    Text(conversation.lastMessagePreview)
                        .font(.chatPingFang(16, relativeTo: .body))
                        .foregroundStyle(Color(uiColor: .systemGray))
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if conversation.isMuted {
                        Image(systemName: "bell.slash.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    Circle()
                        .fill(Color.chatUnreadAccent)
                        .frame(width: 11, height: 11)
                        .opacity(conversation.hasUnread ? 1 : 0)
                        .padding(.trailing, ChatMetrics.Spacing.l)
                        .accessibilityHidden(true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: 57, alignment: .top)
    }

    private var title: some View {
        Text(conversation.title)
            .font(.chatPingFang(18, weight: .medium, relativeTo: .headline))
            .foregroundStyle(Color.primary)
            .lineLimit(1)
            .truncationMode(.tail)
    }

    private var timestamp: some View {
        Text(conversation.timestampDisplay)
            .font(.chatPingFang(14, relativeTo: .subheadline))
            .foregroundStyle(Color(uiColor: .systemGray3))
            .padding(.trailing, timestampTrailingInset)
    }

    private var avatar: some View {
        ChatWindowAvatar(participant: .assistant, size: 57)
    }
}
