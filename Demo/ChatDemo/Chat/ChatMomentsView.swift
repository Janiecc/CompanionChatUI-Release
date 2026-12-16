import Combine
import SwiftUI
import UIKit

/// assistant Info → 朋友圈. Local Mock presentation for an entity that has no
/// production backend yet: the latest ten posts, newest first, each owning its
/// own likes, favorite, comments and composer draft. The composer is a separate
/// bottom row so the system keyboard moves it and the scroll viewport together.
struct ChatMomentsTab: View {
    let dark: Bool
    let foreground: Color
    let glass: Glass
    /// The Info page keeps all three tabs mounted; switching away must not
    /// leave an off-screen field as first responder.
    let isActive: Bool

    @State private var state: ChatMomentsState
    @State private var showsFeedUnavailable = false
    @State private var cardHeights: [UUID: CGFloat] = [:]
    @State private var photoViewer: ChatMomentsPhotoViewerItem?
    @State private var idleDraft = ""
    @State private var showsSelectHint = false
    @State private var keyboardVisible = false
    @FocusState private var composerFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(dark: Bool, foreground: Color, glass: Glass, isActive: Bool,
         source: ChatMomentsSource) {
        self.dark = dark
        self.foreground = foreground
        self.glass = glass
        self.isActive = isActive
        _state = State(initialValue: ChatMomentsState(source: source))
    }

    private var secondary: Color { foreground.opacity(dark ? 0.57 : 0.53) }
    private var commentBody: Color { foreground.opacity(dark ? 0.82 : 0.66) }
    private var divider: Color { foreground.opacity(0.11) }
    private var heartColor: Color {
        dark ? .white : Color(red: 0.87, green: 0.43, blue: 0.51)
    }
    private var fieldFill: Color { foreground.opacity(dark ? 0.05 : 0.08) }
    private var fieldStroke: Color { foreground.opacity(dark ? 0.16 : 0.14) }
    private var actionColor: Color { foreground.opacity(dark ? 0.78 : 0.62) }
    private var replyAccent: Color {
        dark ? .white : Color(red: 0.87, green: 0.43, blue: 0.51)
    }
    private var replyChipFill: Color {
        dark ? foreground.opacity(0.12) : .white
    }
    private var expandAnimation: Animation? {
        reduceMotion ? nil : .default
    }
    private var likeAnimation: Animation? {
        reduceMotion ? nil : .default
    }

    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                GeometryReader { viewport in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 0) {
                            moreEntry
                            if state.posts.isEmpty {
                                unavailableCard
                                    .padding(.top, 16)
                            } else {
                                ForEach(state.posts) { post in
                                    momentCard(post, proxy: proxy)
                                        .padding(.top, 16)
                                        .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { height in
                                            let previous = cardHeights.updateValue(height, forKey: post.id)
                                            guard post.id == state.activePostID, composerFocused,
                                                  let previous, height > previous + 0.5 else { return }
                                            revealActive(proxy, animated: false)
                                        }
                                    Color.clear
                                        .frame(height: Self.bottomAnchorGap)
                                        .id(Self.bottomAnchor(post.id))
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 2)
                        .padding(.bottom, 14)
                    }
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                    .scrollEdgeEffectStyle(.soft, for: .bottom)
                    .mask {
                        // A minimal native-compatible fade at the bottom edge so
                        // browsing content dissolves into the page background
                        // instead of meeting the composer lane at a hard line.
                        // The selected card's bottom anchor sits exactly above
                        // this band, so first-focus targeting stays fully visible.
                        let fade = Self.bottomEdgeFade
                        let opaque = max(0, 1 - fade / max(1, viewport.size.height))
                        LinearGradient(
                            stops: [
                                .init(color: .black, location: 0),
                                .init(color: .black, location: opaque),
                                .init(color: .clear, location: 1),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                    .onChange(of: viewport.size.height) { previous, height in
                        // Follow the keyboard's actual layout above the composer.
                        if height < previous { revealActive(proxy, animated: false) }
                    }
                }
                if !state.posts.isEmpty {
                    // The composer is a sibling below the scroll view, not an
                    // overlay: content clips at its upper edge and can never
                    // bleed behind the transparent pill.
                    composer()
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
                keyboardVisible = true
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
                keyboardVisible = false
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidShowNotification)) { _ in
                if composerFocused { revealAfterLayout(proxy, animated: false) }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardDidChangeFrameNotification)) { _ in
                if composerFocused, keyboardVisible { revealAfterLayout(proxy, animated: false) }
            }
            .onChange(of: composerFocused) { _, focused in
                if focused { revealAfterLayout(proxy, animated: false) }
            }
            .onChange(of: state.activePostID) { _, active in
                if active == nil {
                    composerFocused = false
                } else {
                    showsSelectHint = false
                }
            }
        }
        .onChange(of: isActive) { _, active in
            if !active { composerFocused = false }
        }
        .alert("完整朋友圈尚未接入", isPresented: $showsFeedUnavailable) {
            Button("好", role: .cancel) { }
        } message: {
            Text(state.isLocalPreview
                 ? "当前只提供本地 Mock 的朋友圈预览，完整时间线与发布流程尚未接入。"
                 : "生产数据契约尚未提供，因此这里不展示任何虚构动态。")
        }
        .fullScreenCover(item: $photoViewer) { item in
            ChatMomentsPhotoViewer(fixture: item.fixture)
                .presentationBackground(.black)
        }
        .accessibilityIdentifier("chat.info.moments")
    }

    private var moreEntry: some View {
        Button {
            showsFeedUnavailable = true
        } label: {
            HStack(spacing: 3) {
                Text("更多朋友圈")
                    .font(.chatPingFang(14, relativeTo: .subheadline))
                    .foregroundStyle(secondary)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(secondary.opacity(0.7))
            }
            .frame(minHeight: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .frame(minHeight: 20, alignment: .leading)
        .accessibilityIdentifier("chat.info.moments.more")
    }

    private func momentCard(_ post: ChatMomentsPost, proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            authorHeader(post)
            Text(post.body)
                .font(.chatPingFang(14, relativeTo: .subheadline))
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 12)
            if !post.photos.isEmpty {
                photoRow(post.photos)
                    .padding(.top, 11)
            }
            actionRow(post, proxy: proxy)
                .padding(.top, 11)
            if !post.comments.isEmpty {
                Rectangle()
                    .fill(divider)
                    .frame(height: 0.5)
                    .padding(.top, 11)
                commentSection(post, proxy: proxy)
            }
        }
        .padding(.horizontal, 11)
        .padding(.top, 16)
        .padding(.bottom, 13)
        .glassEffect(glass, in: .rect(cornerRadius: 26))
        .accessibilityIdentifier("chat.info.moments.card")
    }

    private func authorHeader(_ post: ChatMomentsPost) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ChatWindowAvatar(participant: post.author.participant, size: 50)
            VStack(alignment: .leading, spacing: 3) {
                Text(post.author.name)
                    .font(.chatPingFang(16, weight: .medium, relativeTo: .body))
                Text(post.relativeTime)
                    .font(.chatPingFang(14, relativeTo: .subheadline))
                    .foregroundStyle(secondary)
            }
            .padding(.top, 2)
        }
        .padding(.leading, -2)
    }

    private func photoRow(_ photos: [ChatMomentsPhotoFixture]) -> some View {
        HStack(spacing: 12) {
            ForEach(Array(photos.enumerated()), id: \.offset) { _, fixture in
                Button {
                    photoViewer = ChatMomentsPhotoViewerItem(fixture: fixture)
                } label: {
                    ChatMomentsPhotoView(fixture: fixture)
                        .frame(width: 76, height: 76)
                        .clipShape(.rect(cornerRadius: 3))
                        .contentShape(.rect(cornerRadius: 3))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("查看图片")
                .accessibilityAddTraits(.isButton)
            }
        }
    }

    private func actionRow(_ post: ChatMomentsPost, proxy: ScrollViewProxy) -> some View {
        let liked = state.isLiked(post.id)
        let expanded = state.areActionsExpanded(post.id)
        let likers = state.likers(for: post.id)
        return HStack(alignment: .center, spacing: 8) {
            Button {
                withAnimation(likeAnimation) {
                    state.toggleLike(for: post.id)
                }
            } label: {
                Image(systemName: liked ? "heart.fill" : "heart")
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(heartColor)
                    .frame(width: 23, height: 23)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(liked ? "取消喜欢" : "喜欢")
            .accessibilityAddTraits(liked ? .isSelected : [])
            .accessibilityIdentifier("chat.info.moments.like")

            if !likers.isEmpty {
                likerStrip(likers, postID: post.id)
                    .frame(maxWidth: 135, alignment: .leading)
            }

            Spacer(minLength: 4)

            if expanded {
                Button {
                    withAnimation(expandAnimation) {
                        state.toggleFavorite(for: post.id)
                    }
                } label: {
                    Image(systemName: state.isFavorited(post.id) ? "star.fill" : "star")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(state.isFavorited(post.id) ? heartColor : actionColor)
                        .frame(width: 23, height: 23)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(state.isFavorited(post.id) ? "取消收藏" : "收藏")
                .accessibilityAddTraits(state.isFavorited(post.id) ? .isSelected : [])
                .accessibilityIdentifier("chat.info.moments.favorite")
                .transition(.move(edge: .trailing).combined(with: .opacity))

                Button {
                    openComment(post.id, proxy: proxy)
                } label: {
                    Image(systemName: "bubble.left")
                        .font(.system(size: 16, weight: .regular))
                        .foregroundStyle(actionColor)
                        .frame(width: 23, height: 23)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("评论")
                .accessibilityIdentifier("chat.info.moments.comment")
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }

            // The ellipsis is the trailing anchor: revealing 收藏/评论 grows
            // leftwards into the spacer and never moves this control.
            Button {
                withAnimation(expandAnimation) {
                    state.toggleActions(for: post.id)
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(actionColor)
                    .frame(width: 23, height: 23)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(expanded ? "收起互动操作" : "展开互动操作")
            .accessibilityIdentifier("chat.info.moments.actions")
        }
        .frame(height: 23)
        .animation(expandAnimation, value: expanded)
    }

    /// Five 23pt avatars plus 5pt gaps is the widest viewport we show; further
    /// likers stay reachable through the native horizontal scroll gesture.
    private func likerStrip(_ likers: [ChatMomentsLiker], postID: UUID) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: 5) {
                ForEach(likers) { liker in
                    likerAvatar(liker)
                        .transition(.asymmetric(
                            insertion: .scale(scale: 0.15, anchor: .center).combined(with: .opacity),
                            removal: .scale(scale: 0.15, anchor: .center).combined(with: .opacity)
                        ))
                }
            }
            .padding(.trailing, 1)
        }
        .scrollIndicators(.hidden)
        .scrollDisabled(likers.count <= 5)
        .clipped()
        .animation(likeAnimation, value: state.isLiked(postID))
    }

    @ViewBuilder private func likerAvatar(_ liker: ChatMomentsLiker) -> some View {
        if let author = liker.author {
            ChatWindowAvatar(participant: author.participant, size: 23)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(author.name)
        } else {
            Circle()
                .fill(foreground.opacity(dark ? 0.16 : 0.13))
                .frame(width: 23, height: 23)
                .overlay {
                    Image(systemName: "person.fill")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(foreground.opacity(0.42))
                }
                .accessibilityHidden(true)
        }
    }

    private func commentSection(_ post: ChatMomentsPost, proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(post.comments.enumerated()), id: \.element.id) { index, comment in
                if index > 0 {
                    Rectangle()
                        .fill(divider)
                        .frame(height: 0.5)
                        .padding(.top, 11)
                }
                commentRow(comment) {
                    reply(to: comment, in: post, proxy: proxy)
                }
                .padding(.top, 11)
                .id(comment.id)
            }
        }
    }

    private func commentRow(_ comment: ChatMomentsComment, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 5) {
                Text(comment.authorLine)
                    .font(.chatPingFang(14, weight: .medium, relativeTo: .subheadline))
                    .foregroundStyle(foreground)
                Text(comment.text)
                    .font(.chatPingFang(14, relativeTo: .subheadline))
                    .lineSpacing(3)
                    .foregroundStyle(commentBody)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("回复这条评论")
    }

    /// Always-mounted composer lane. Idle presence never selects a post: the
    /// text field stays inert until 评论 or a comment row chooses one.
    private func composer() -> some View {
        let postID = state.activePostID
        let target = postID.flatMap { state.replyTarget(for: $0) }
        let prompt = postID == nil
            ? "点选朋友圈后评论"
            : (target == nil ? "说点什么" : "")
        return HStack(spacing: 10) {
            ChatWindowAvatar(participant: .user, size: 36)
            HStack(spacing: 0) {
                if let target, let postID {
                    replyChip(target, postID: postID)
                        .padding(.leading, 16)
                        .padding(.trailing, 8)
                        .transition(.move(edge: .leading).combined(with: .opacity))
                }
                TextField(
                    "",
                    text: composerDraft(for: postID),
                    prompt: Text(prompt).foregroundStyle(secondary.opacity(0.85))
                )
                .font(.chatPingFang(14, relativeTo: .subheadline))
                .foregroundStyle(foreground)
                .textFieldStyle(.plain)
                .tint(dark ? .white : foreground)
                .submitLabel(.send)
                .focused($composerFocused)
                .onSubmit { send() }
                .accessibilityLabel(target.map { "回复 \($0.name)" }
                                    ?? (postID == nil ? "评论，请先选择一条朋友圈" : "评论"))
                .accessibilityIdentifier("chat.info.moments.composer")
                .padding(.leading, target == nil ? 16 : 8)
                .padding(.trailing, 16)
                .frame(minHeight: 36)
            }
            .frame(minHeight: 36)
            .background { Capsule().fill(fieldFill) }
            .overlay { Capsule().strokeBorder(fieldStroke, lineWidth: 1) }
            .animation(expandAnimation, value: target)
        }
        .padding(.horizontal, 16)
        .padding(.top, 0)
        .padding(.bottom, 10)
        .overlay(alignment: .top) {
            if showsSelectHint, postID == nil {
                Text("先点选一条朋友圈的评论")
                    .font(.chatPingFang(12, relativeTo: .caption))
                    .foregroundStyle(secondary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 30)
                    .background {
                        Capsule()
                            .fill(fieldFill)
                            .overlay { Capsule().strokeBorder(fieldStroke, lineWidth: 1) }
                    }
                    .offset(y: -34)
                    .transition(.opacity)
                    .accessibilityHidden(true)
            }
        }
        .overlay {
            if postID == nil {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture {
                        withAnimation(expandAnimation) { showsSelectHint = true }
                    }
                    .accessibilityLabel("先点选一条朋友圈的评论")
            }
        }
        .animation(expandAnimation, value: showsSelectHint)
    }

    private func composerDraft(for postID: UUID?) -> Binding<String> {
        guard let postID else {
            return Binding(get: { idleDraft }, set: { idleDraft = $0 })
        }
        return Binding(
            get: { state.draft(for: postID) },
            set: { state.setDraft($0, for: postID) }
        )
    }

    /// Figma 580:5913: a compact 23pt chip inside the leading side of the
    /// 36pt capsule. Longer names truncate and leave room for the real field.
    private func replyChip(_ target: ChatMomentsAuthor, postID: UUID) -> some View {
        HStack(spacing: 4) {
            Text("回复 \(target.name)")
                .font(.chatPingFang(12, relativeTo: .caption))
                .lineLimit(1)
                .truncationMode(.tail)
            Button {
                state.clearReply(for: postID)
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .frame(width: 16, height: 23)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("取消回复")
        }
        .foregroundStyle(replyAccent)
        .padding(.leading, 8)
        .padding(.trailing, 6)
        .frame(maxWidth: 150, minHeight: 23)
        .background { Capsule().fill(replyChipFill) }
        .accessibilityElement(children: .contain)
    }

    private var unavailableCard: some View {
        let unavailable = state.isUnavailable
        return VStack(spacing: 10) {
            Image(systemName: unavailable ? "rectangle.on.rectangle.slash" : "text.bubble")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(secondary)
            Text(unavailable ? "朋友圈内容尚未接入" : "还没有朋友圈")
                .font(.chatPingFang(16, weight: .medium, relativeTo: .body))
            Text(unavailable ? "生产数据契约尚未提供，暂不展示虚构动态。" : "本地 Mock 暂无动态。")
                .font(.chatPingFang(13, relativeTo: .footnote))
                .foregroundStyle(secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 24)
        .padding(.vertical, 48)
        .glassEffect(glass, in: .rect(cornerRadius: 26))
        .accessibilityElement(children: .combine)
    }

    private func openComment(_ postID: UUID, proxy: ScrollViewProxy) {
        let wasFocused = composerFocused
        withAnimation(expandAnimation) {
            state.selectForComment(postID)
        }
        if wasFocused {
            revealAfterLayout(proxy)
        } else {
            requestComposerFocus()
        }
    }

    private func reply(to comment: ChatMomentsComment, in post: ChatMomentsPost,
                       proxy: ScrollViewProxy) {
        let wasFocused = composerFocused
        withAnimation(expandAnimation) {
            state.beginReply(to: comment, in: post.id)
        }
        if wasFocused {
            revealAfterLayout(proxy)
        } else {
            requestComposerFocus()
        }
    }

    private func requestComposerFocus() {
        Task { @MainActor in
            await Task.yield()
            guard isActive, state.activePostID != nil else { return }
            composerFocused = true
        }
    }

    private func send() {
        guard state.activePostID != nil else {
            withAnimation(expandAnimation) { showsSelectHint = true }
            return
        }
        _ = withAnimation(reduceMotion ? nil : .easeOut(duration: 0.26)) {
            state.send()
        }
    }

    private func revealAfterLayout(_ proxy: ScrollViewProxy, animated: Bool = true) {
        Task { @MainActor in
            await Task.yield()
            revealActive(proxy, animated: animated)
        }
    }

    private func revealActive(_ proxy: ScrollViewProxy, animated: Bool) {
        guard isActive, composerFocused, let postID = state.activePostID else { return }
        let target = Self.bottomAnchor(postID)
        if animated, !reduceMotion {
            withAnimation(.default) { proxy.scrollTo(target, anchor: .bottom) }
        } else {
            proxy.scrollTo(target, anchor: .bottom)
        }
    }

    private static let bottomAnchorGap: CGFloat = 10
    private static let bottomEdgeFade: CGFloat = 10

    private static func bottomAnchor(_ postID: UUID) -> String {
        "chat.info.moments.bottom.\(postID.uuidString)"
    }
}

private struct ChatMomentsPhotoViewerItem: Identifiable {
    let id = UUID()
    let fixture: ChatMomentsPhotoFixture
}

/// Full-screen viewer for the same procedural fixture the card draws. The
/// fixture is a SwiftUI view rather than a `UIImage`, so the existing chat
/// photo viewer cannot host it; zoom and dismissal remain native gestures.
private struct ChatMomentsPhotoViewer: View {
    let fixture: ChatMomentsPhotoFixture
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var scale: CGFloat = 1
    @State private var baseScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var baseOffset: CGSize = .zero

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GeometryReader { geometry in
                ChatMomentsPhotoView(fixture: fixture)
                    .aspectRatio(1, contentMode: .fit)
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(
                        MagnifyGesture()
                            .onChanged { value in
                                scale = min(5, max(1, baseScale * value.magnification))
                            }
                            .onEnded { _ in
                                baseScale = scale
                                if scale <= 1 { offset = .zero; baseOffset = .zero }
                            }
                    )
                    .simultaneousGesture(
                        DragGesture()
                            .onChanged { value in
                                guard scale > 1 else { return }
                                offset = CGSize(width: baseOffset.width + value.translation.width,
                                                height: baseOffset.height + value.translation.height)
                            }
                            .onEnded { _ in
                                baseOffset = offset
                            }
                    )
                    .onTapGesture(count: 2) {
                        let target: CGFloat = scale > 1 ? 1 : 2.5
                        baseScale = target
                        offset = .zero
                        baseOffset = .zero
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.20)) {
                            scale = target
                        }
                    }
                    .accessibilityLabel("图片，可双指缩放")
            }
            .ignoresSafeArea()
        }
        .overlay(alignment: .topTrailing) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.5), in: .circle)
            }
            .padding(16)
            .accessibilityLabel("关闭图片")
        }
        .statusBarHidden()
    }
}

private struct ChatMomentsPhotoView: View {
    let fixture: ChatMomentsPhotoFixture

    var body: some View {
        switch fixture {
        case .demo:
            GeometryReader { geometry in
                Image(uiImage: ChatPhotoImages.thumbnail(.demoSample))
                    .resizable()
                    .scaledToFill()
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
            }
        }
    }
}
