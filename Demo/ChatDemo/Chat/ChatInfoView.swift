import ChatMotion
import PhotosUI
import SwiftUI

struct ChatInfoView: View {
    @ObservedObject var appearance: ChatAppearanceStore
    let wallpaper: ChatWallpaperID
    let scene: ChatWallpaperScene
    let wallpaperViewport: CGSize
    let data: ChatInfoData
    let isPagePresented: Bool
    let reveal: ChatInfoRevealPresentation
    let onCacheVisible: () async -> Void
    let onSelectModel: (ChatInfoData.ModelSelection) -> Void
    let onClose: () -> Void
    let motion: any ChatMotionProviding

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var debugSettings = ChatGlassSettings.shared
    @State private var presentation = ChatInfoPresentation()
    @Namespace private var tabHighlight
    @State private var modelCardFrame = CGRect.zero
    @State private var detail: Detail?
    @State private var confirmsRemoval = false
    @State private var avatarDraft: ChatPhotoDraft?
    @State private var wallpaperDraft: ChatPhotoDraft?
    @State private var pendingPhotoDraft: ChatPhotoDraft?
    @State private var showsPhotoPicker = false
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var photoPurpose: ChatPhotoPurpose = .wallpaper
    @State private var error: String?

    private enum Detail: String, Hashable, Identifiable {
        case history = "聊天记录"
        case injection = "当前会话实际注入记录"
        case context = "上下文组成"
        case modelSettings = "模型配置"

        var id: Self { self }

        var symbol: String {
            switch self {
            case .history: "clock.arrow.circlepath"
            case .injection: "tray"
            case .context: "text.document"
            case .modelSettings: "gearshape"
            }
        }
    }

    private var dark: Bool { scene == .deepBlue }
    private var foreground: Color { scene.wallpaperForeground }
    private var secondary: Color { foreground.opacity(dark ? 0.57 : 0.53) }
    private var divider: Color { foreground.opacity(0.14) }
    private var glass: Glass { debugSettings.tintedGlass(for: scene) }

    private var assistant: ChatParticipantPreview {
        var participant = ChatParticipantPreview.assistant
        participant.avatarFileURL = appearance.avatarURL
        return participant
    }

    private var currentModelTitle: String { data.selection.model.displayName }
    private var runtimeLabel: String { "\(currentModelTitle) · \(data.selection.quality)" }

    private func selectModelFromList(_ model: ChatInfoData.Model) {
        if let quality = model.qualityOptions.first, model != data.selection.model {
            onSelectModel(.init(model: model, quality: quality))
        }
        presentation.menu = .model
    }

    private var isCacheVisible: Bool {
        isPagePresented && presentation.tab == .information && detail == nil
    }

    var body: some View {
        reveal.reveal(dark: dark) { page }
        .overlay { menuLayer }
        .task(id: isCacheVisible) {
            if isCacheVisible { await onCacheVisible() }
        }
        .coordinateSpace(name: "chat.info")
        .foregroundStyle(foreground)
        .preferredColorScheme(dark ? .dark : .light)
        .fullScreenCover(item: $detail) { item in
            NavigationStack {
                detailDestination(item)
            }
            // Pages opened from Chat Info stay on the light design regardless
            // of the wallpaper scene (the deep-blue wallpaper prefers dark).
            .preferredColorScheme(.light)
        }
        .photosPicker(isPresented: $showsPhotoPicker, selection: $pickedPhoto, matching: .images)
        .task(id: pickedPhoto) { if let pickedPhoto { await importPhoto(pickedPhoto, for: photoPurpose) } }
        .task(id: showsPhotoPicker ? nil : pendingPhotoDraft?.id) {
            guard !showsPhotoPicker, let draft = pendingPhotoDraft else { return }
            // The native Photos picker must finish dismissing before the finder opens.
            do { try await Task.sleep(for: .milliseconds(450)) } catch { return }
            switch draft.purpose {
            case .avatar: avatarDraft = draft
            case .wallpaper: wallpaperDraft = draft
            }
            pendingPhotoDraft = nil
        }
        .sheet(item: $avatarDraft) { draft in
            ChatPhotoFinder(draft: draft, assistant: assistant, wallpaperViewport: wallpaperViewport) { jpeg, _, _, _ in
                try appearance.setAvatar(jpeg)
            }
            .presentationBackground(.black)
            .presentationDetents([.large])
            .presentationDragIndicator(.hidden)
            .presentationCornerRadius(40)
            .interactiveDismissDisabled(true)
        }
        .fullScreenCover(item: $wallpaperDraft) { draft in
            ChatPhotoFinder(draft: draft, assistant: assistant, wallpaperViewport: wallpaperViewport) { jpeg, brightness, mode, cropChanged in
                guard let brightness else { throw CocoaError(.fileReadCorruptFile) }
                try appearance.applyWallpaper(jpeg, brightness: brightness, mode: mode,
                                              replacing: draft.wallpaperID, cropChanged: cropChanged)
            }
        }
        .alert("删除所选背景？", isPresented: $confirmsRemoval) {
            Button("取消", role: .cancel) { }
            Button("删除", role: .destructive) {
                save {
                    try appearance.removeWallpapers(presentation.wallpapersToDelete)
                    presentation.finishEditingWallpapers()
                }
            }
        }
        .alert("操作未完成", isPresented: Binding(
            get: { error != nil }, set: { if !$0 { error = nil } }
        )) {
            Button("好", role: .cancel) { error = nil }
        } message: { Text(error ?? "") }
        .accessibilityIdentifier("chat.info")
    }

    private var page: some View {
        VStack(spacing: 0) {
            header
            tabContent.padding(.top, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private var header: some View {
        VStack(spacing: 0) {
            ChatWindowAvatar(participant: assistant, size: ChatInfoLayout.avatarSize)
            Text(assistant.name)
                .font(.system(size: 20, weight: .semibold))
                .frame(minHeight: 22)
                .padding(.top, 10)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 5) {
                ForEach(ChatInfoTab.allCases) { tab in
                    let selected = presentation.tab == tab
                    // Same interaction as the model settings page: the
                    // capsule snaps instantly (no easing) while the content
                    // below slides sideways on its own.
                    Button { presentation.select(tab) } label: {
                        Text(tab.rawValue)
                            .font(.chatPingFang(14, relativeTo: .subheadline))
                            .foregroundStyle(selected ? foreground : foreground.opacity(0.30))
                            .padding(.horizontal, 12)
                            .frame(minWidth: 54, minHeight: 24)
                            .background {
                                if selected {
                                    Color.clear
                                        .glassEffect(glass, in: .capsule)
                                        .matchedGeometryEffect(id: "selected", in: tabHighlight)
                                }
                            }
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                    .accessibilityIdentifier(tab.accessibilityID)
                }
            }
            .padding(.top, 6)
        }
        .padding(.top, ChatInfoLayout.avatarTopInset)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .top) {
            HStack {
                ChatWindowGlassButton(symbol: "chevron.left", label: "返回聊天", size: 50,
                                      glass: glass, iconColor: foreground, action: onClose)
                    .accessibilityIdentifier("chat.info.back")
                Spacer()
                ChatWindowGlassButton(symbol: "ellipsis", label: "更多", size: 50,
                                      glass: glass, iconColor: foreground) { presentation.menu = .more }
                    .accessibilityIdentifier("chat.info.more")
            }
            .padding(.horizontal, 16)
            .padding(.top, 9)
        }
    }

    private var tabContent: some View {
        GeometryReader { geometry in
            HStack(spacing: 0) {
                ForEach(ChatInfoTab.allCases) { tab in
                    tabPage(tab)
                        .frame(width: geometry.size.width, height: geometry.size.height)
                        .allowsHitTesting(presentation.tab == tab)
                        .accessibilityHidden(presentation.tab != tab)
                }
            }
            .offset(x: -CGFloat(tabIndex) * geometry.size.width)
            .animation(GavanieMotionProvider.chatInfoTabAnimation(reduceMotion: reduceMotion), value: presentation.tab)
        }
    }

    private var tabIndex: Int {
        ChatInfoTab.allCases.firstIndex(of: presentation.tab) ?? 0
    }

    @ViewBuilder private func tabPage(_ tab: ChatInfoTab) -> some View {
        switch tab {
        case .information:
            ScrollView {
                information
                    .padding(.horizontal, 16)
                    .padding(.bottom, 24)
            }
        case .wallpaper:
            ScrollView { wallpaperStrip }
                .safeAreaInset(edge: .bottom, spacing: 8) { wallpaperActions }
        case .moments:
            ChatMomentsTab(dark: dark, foreground: foreground, glass: glass,
                           isActive: presentation.tab == .moments && isPagePresented, source: data.moments)
        }
    }

    private var information: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                presentation.menu = .model
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("当前模型").foregroundStyle(secondary)
                        Text(runtimeLabel)
                    }
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(secondary)
                }
                .font(.chatPingFang(14, relativeTo: .subheadline))
                .padding(.horizontal, 23)
                .frame(minHeight: 65)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("当前模型")
            .accessibilityValue(runtimeLabel)
            .accessibilityIdentifier("chat.info.model")
            .modifier(ChatInfoGlassCard(glass: glass, radius: 23))
            .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .named("chat.info")) }) {
                modelCardFrame = $0
            }

            detailRow(.history, minHeight: 49)
                .modifier(ChatInfoGlassCard(glass: glass, radius: 24))
                .padding(.top, 14)

            sectionHeading("记忆与上下文")
                .padding(.top, 20)
                .padding(.bottom, 16)
            VStack(spacing: 0) {
                detailRow(.injection, status: data.injectionLabel)
                Rectangle().fill(divider).frame(height: 0.5).padding(.horizontal, 21)
                detailRow(.context, status: data.contextLabel)
            }
            .padding(.vertical, 2)
            .modifier(ChatInfoGlassCard(glass: glass, radius: 23))

            sectionHeading("缓存命中率")
                .padding(.top, 20)
                .padding(.bottom, 16)
            cacheCard
        }
    }

    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(.chatPingFang(16, weight: .medium, relativeTo: .body))
            .foregroundStyle(secondary)
            .frame(minHeight: 20)
            .accessibilityAddTraits(.isHeader)
    }

    private func detailRow(_ item: Detail, minHeight: CGFloat = 44, status: String? = nil) -> some View {
        Button { detail = item } label: {
            HStack {
                Text(item.rawValue)
                    .font(.chatPingFang(14, relativeTo: .subheadline))
                Spacer(minLength: 8)
                if let status {
                    Text(status)
                        .font(.chatPingFang(12, relativeTo: .caption))
                        .foregroundStyle(secondary)
                        .fixedSize()
                }
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium)).foregroundStyle(secondary)
            }
            .padding(.horizontal, 24)
            .frame(minHeight: minHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func detailDestination(_ item: Detail) -> some View {
        ChatInfoDetailPage(title: item.rawValue, onClose: { detail = nil }) {
            switch item {
            case .history:
                ForEach(data.history.filter { !$0.isRecallNotice }) { message in
                    ChatInfoDetailRow(title: message.isPhotoMessage ? "照片" : message.isStickerMessage ? "贴纸" : message.text,
                                      subtitle: message.groupEndTimestamp)
                }
            case .modelSettings:
                ForEach(data.models) { model in
                    ChatInfoSectionHeading(model.displayName)
                    ForEach(model.qualityOptions, id: \.self) { quality in
                        Button {
                            onSelectModel(.init(model: model, quality: quality))
                        } label: {
                            ChatInfoDetailRow(title: quality,
                                              subtitle: data.selection == .init(model: model, quality: quality) ? "当前" : "")
                        }
                        .buttonStyle(.plain)
                    }
                }
            case .injection:
                ChatInfoDiagnosticsDetails(data: data, section: .injection)
            case .context:
                ChatInfoDiagnosticsDetails(data: data, section: .context)
            }
        }
    }

    private var cacheCard: some View {
        let usage = data.cache
        return VStack(spacing: 16) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top) {
                    cacheSummary(usage)
                    Spacer(minLength: 12)
                    cacheCounts(usage)
                }
                VStack(alignment: .leading, spacing: 8) {
                    cacheSummary(usage)
                    cacheCounts(usage)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            GavanieMotionProvider.chatInfoCacheProgress(
                fraction: usage?.fraction, stage: data.cacheLoadStage,
                hasValidSnapshot: data.hasValidCacheSnapshot, isVisible: isCacheVisible
            ) { displayedProgress in
                GeometryReader { geometry in
                    ZStack(alignment: .leading) {
                        Capsule().fill(foreground.opacity(0.12))
                        Capsule()
                            .fill(dark ? .white : Color(red: 0.50, green: 0.73, blue: 0.93))
                            .frame(width: geometry.size.width * displayedProgress)
                    }
                }
            }
            .frame(height: 10)
            .accessibilityHidden(true)
        }
        .padding(.horizontal, 21)
        .padding(.vertical, 16)
        .frame(minHeight: 114)
        .modifier(ChatInfoGlassCard(glass: glass, radius: 23))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("chat.info.cache")
    }

    private func cacheSummary(_ usage: ChatInfoData.CacheUsage?) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text("当前对话缓存命中")
                .font(.chatPingFang(14, relativeTo: .subheadline)).foregroundStyle(secondary)
            Text(usage?.fraction.formatted(.percent.precision(.fractionLength(1))) ?? "未知")
                .font(.system(size: 20, weight: .semibold))
        }
    }

    private func cacheCounts(_ usage: ChatInfoData.CacheUsage?) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 7) {
            GridRow { cacheCount("缓存输入", usage?.hit) }
            GridRow { cacheCount("未命中", usage?.miss) }
        }
    }

    private func cacheCount(_ title: String, _ count: Int?) -> some View {
        Group {
            Text(title).font(.chatPingFang(14, relativeTo: .subheadline)).foregroundStyle(secondary)
            Text(count?.formatted() ?? "未知").font(.system(size: 16, weight: .medium))
        }
    }

    private var wallpaperStrip: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: 13.3) {
                ForEach(appearance.wallpapers) { id in wallpaperCard(id) }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder private func wallpaperCard(_ id: ChatWallpaperID) -> some View {
        let isCurrent = wallpaper == id
        let editing = presentation.isEditingWallpapers
        let selected = presentation.wallpapersToDelete.contains(id)
        let canRemove = id.importID != nil
        let card = Button {
            if editing {
                presentation.toggleRemoval(of: id)
            } else {
                openWallpaperFinder(id)
            }
        } label: {
            VStack(spacing: 10) {
                wallpaperThumbnail(id)
                    .frame(width: 128.7, height: 279)
                    .clipShape(.rect(cornerRadius: 18))
                if editing {
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 23, weight: .medium))
                        .foregroundStyle(foreground.opacity(canRemove ? 1 : 0.30))
                        .frame(minWidth: 44, minHeight: 44)
                } else {
                    Text(isCurrent ? "当前" : " ")
                        .font(.chatPingFang(16, relativeTo: .body))
                        .foregroundStyle(secondary)
                        .padding(.top, 3)
                }
            }
            .contentShape(Rectangle())
        }
        .disabled(editing && !canRemove)
        .accessibilityLabel(id.title)
        .accessibilityValue(isCurrent ? "当前" : "")
        .accessibilityAddTraits((editing ? selected : isCurrent) ? .isSelected : [])

        if editing {
            card.buttonStyle(ChatWallpaperSelectionStyle())
        } else {
            card.buttonStyle(.plain)
        }
    }

    private func openWallpaperFinder(_ id: ChatWallpaperID) {
        guard let pixels = ChatWallpaperCropSource.image(for: id, appearance: appearance) else {
            error = "读取背景失败，请重新选择。"
            return
        }
        wallpaperDraft = ChatPhotoDraft(image: pixels, purpose: .wallpaper, wallpaperID: id,
                                        appearanceMode: appearance.appearanceMode(for: id),
                                        initialScene: appearance.scene(for: id))
    }

    @ViewBuilder private func wallpaperThumbnail(_ id: ChatWallpaperID) -> some View {
        ChatWallpaperThumbnail(wallpaper: id, appearance: appearance)
    }

    private var wallpaperActions: some View {
        let editing = presentation.isEditingWallpapers
        let hasSelection = !presentation.wallpapersToDelete.isEmpty
        return HStack {
            Button {
                if editing { confirmsRemoval = true }
                else { pickPhoto(for: .wallpaper) }
            } label: {
                Text(editing ? "删除" : "添加背景")
                    .font(.chatPingFang(17, weight: .medium, relativeTo: .body))
                    .foregroundStyle(editing ? Color.red.opacity(hasSelection ? 1 : 0.45) : foreground)
                    .padding(.horizontal, 20)
                    .frame(minWidth: 108, minHeight: 50)
                    .glassEffect(glass.interactive(), in: .capsule)
            }
            .buttonStyle(.plain)
            .disabled(editing && !hasSelection)
            Spacer()
            ChatWindowGlassButton(symbol: editing ? "checkmark" : "pencil",
                                  label: editing ? "完成编辑背景" : "编辑背景",
                                  size: 50, glass: glass, iconColor: foreground) {
                presentation.toggleWallpaperEditing()
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 11)
    }

    private var menuLayer: some View {
        GeometryReader { geometry in
            let viewport = geometry.size
            ZStack(alignment: .topTrailing) {
                if let menu = presentation.menu {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { presentation.menu = nil }
                        .accessibilityHidden(true)
                        .ignoresSafeArea()
                    menuPanel(menu, in: viewport)
                        .id(menu)
                        .transition(motion.transition(for: .menu, reduceMotion: reduceMotion))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .animation(motion.animation(for: .menu, reduceMotion: reduceMotion), value: presentation.menu)
        }
        .allowsHitTesting(presentation.menu != nil)
    }

    private func menuPanel(_ menu: ChatInfoPresentation.Menu, in viewport: CGSize) -> some View {
        let more = menu == .more
        let inset: CGFloat = more ? 16 : 27
        let width = min(more ? 184 : menu == .model ? 238 : 258, max(0, viewport.width - inset - 16))
        let desiredHeight: CGFloat = more ? 121 : menu == .model ? 299 : 600
        let availableHeight = max(0, viewport.height - 12)
        let top = max(0, min(more ? 66 : modelCardFrame.minY, availableHeight - min(200, desiredHeight)))
        let height = min(desiredHeight, availableHeight - top)
        let outline = RoundedRectangle(cornerRadius: more ? 35 : 32)
        return ScrollView {
            menuContent(menu)
                .padding(.horizontal, 24)
                .frame(minHeight: height, alignment: .top)
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(width: width, height: height)
        .foregroundStyle(more ? foreground : Color.black)
        .glassEffect(.regular, in: outline)
        .environment(\.colorScheme, more && dark ? .dark : .light)
        .padding(.top, top)
        .padding(.trailing, inset)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { presentation.menu = nil }
    }

    @ViewBuilder private func menuContent(_ menu: ChatInfoPresentation.Menu) -> some View {
        switch menu {
        case .more:
            VStack(spacing: 0) {
                menuRow("修改头像", leading: "pencil", height: 60) {
                    presentation.menu = nil
                    pickPhoto(for: .avatar)
                }
                Rectangle().fill(divider).frame(height: 0.5)
                menuRow("模型配置", leading: "gearshape", height: 60) {
                    presentation.menu = nil
                    detail = .modelSettings
                }
            }
        case .model:
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    menuHeading("模型")
                    Spacer()
                    Text("本地演示").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                menuRow(currentModelTitle, trailing: "chevron.down", height: 51) {
                    presentation.menu = .modelList
                }
                Rectangle().fill(.black.opacity(0.14)).frame(height: 0.5).padding(.bottom, 11)
                menuHeading("智能")
                ForEach(data.selection.model.qualityOptions, id: \.self) { quality in
                    menuRow(quality, selected: data.selection.quality == quality) {
                        onSelectModel(.init(model: data.selection.model, quality: quality))
                    }
                }
            }
            .padding(.vertical, 12)
        case .modelList:
            VStack(alignment: .leading, spacing: 0) {
                menuRow(currentModelTitle, trailing: "chevron.down") { presentation.menu = .model }
                menuHeading("本地 Demo 模型")
                ForEach(data.models) { item in
                    menuRow(item.displayName, selected: item == data.selection.model) {
                        selectModelFromList(item)
                    }
                }
            }.padding(.vertical, 7)

        }
    }

    private func menuHeading(_ title: String) -> some View {
        Text(title)
            .font(.chatPingFang(13, relativeTo: .footnote))
            .foregroundStyle(.secondary)
            .frame(minHeight: 20)
            .accessibilityAddTraits(.isHeader)
    }

    private func menuRow(_ title: String, leading: String? = nil, trailing: String? = nil,
                         selected: Bool? = nil, height: CGFloat = 44, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if let leading { Image(systemName: leading).frame(width: 22) }
                if let selected {
                    Image(systemName: "checkmark")
                        .frame(width: 22)
                        .opacity(selected ? 1 : 0)
                        .accessibilityHidden(true)
                }
                Text(title).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                if let trailing { Image(systemName: trailing).font(.system(size: 12, weight: .semibold)) }
            }
            .font(.chatPingFang(16, relativeTo: .body))
            .frame(minHeight: height)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected == true ? .isSelected : [])
    }

    private func pickPhoto(for purpose: ChatPhotoPurpose) {
        pickedPhoto = nil
        pendingPhotoDraft = nil
        photoPurpose = purpose
        showsPhotoPicker = true
    }

    private func importPhoto(_ photo: PhotosPickerItem, for purpose: ChatPhotoPurpose) async {
        defer { if pickedPhoto == photo { pickedPhoto = nil } }
        do {
            guard let data = try await photo.loadTransferable(type: Data.self) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let image = await Task.detached(priority: .userInitiated) {
                ChatPhotoImport.image(from: data, maxDimension: 2560)
            }.value
            try Task.checkCancellation()
            guard let image else { throw CocoaError(.fileReadCorruptFile) }
            pendingPhotoDraft = ChatPhotoDraft(image: image, purpose: purpose)
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            self.error = "读取照片失败，请重新选择。"
        }
    }

    private func save(_ operation: () throws -> Void) {
        do { try operation() } catch { self.error = "保存失败，请再试一次。" }
    }
}

private struct ChatWallpaperSelectionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.transaction {
            $0.animation = nil
            $0.disablesAnimations = true
        }
    }
}

private struct ChatInfoGlassCard: ViewModifier {
    let glass: Glass
    let radius: CGFloat

    func body(content: Content) -> some View {
        content.glassEffect(glass, in: .rect(cornerRadius: radius))
    }
}
