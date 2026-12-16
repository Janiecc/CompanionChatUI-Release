import PhotosUI
import SwiftUI

/// Chat Settings — Figma `Chat/settings` (528:5909).
///
/// Production appearance entry reachable from the Chat Home `⋯` menu. It owns
/// the same wallpaper library and glass state as assistant Info / the real Chat;
/// swiping only previews, and both capsule actions open the existing crop
/// finder before anything is applied. No second library or appearance store.
struct ChatSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ObservedObject private var appearance = ChatAppearanceStore.shared

    @State private var previewID: ChatWallpaperID?
    @State private var showsLiquidGlass = false
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var showsPhotoPicker = false
    @State private var pendingDraft: ChatPhotoDraft?
    @State private var finderDraft: ChatPhotoDraft?
    @State private var wallpaperViewport = CGSize.zero
    @State private var notice: Notice?
    @State private var deleteTarget: ChatWallpaperID?

    private struct Notice: Identifiable {
        let title: String
        let message: String
        var id: String { title + message }
    }

    private let historyRows = ["导入聊天记录", "导出聊天记录", "已归档的对话"]

    private var appliedWallpaper: ChatWallpaperID {
        appearance.selection ?? ChatWallpaperID(scene: ChatWallpaperScene.mockDefault)
    }

    /// The carousel's previewed item. It never silently becomes the applied
    /// wallpaper: applying always goes through the existing crop finder.
    private var previewedWallpaper: ChatWallpaperID {
        guard let previewID, appearance.wallpapers.contains(previewID) else {
            return appliedWallpaper
        }
        return previewID
    }

    private var assistant: ChatParticipantPreview {
        var participant = ChatParticipantPreview.assistant
        participant.avatarFileURL = appearance.avatarURL
        return participant
    }

    var body: some View {
        GeometryReader { geometry in
            let contentWidth = max(0, geometry.size.width - 32)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    ChatSettingsHeader(title: "Chat设置") { dismiss() }

                    ChatSettingsSectionTitle("外观")
                        .padding(.top, 25)

                    wallpaperCard(width: contentWidth)
                        .padding(.top, 19)

                    liquidGlassRow
                        .padding(.top, 20)

                    ChatSettingsSectionTitle("聊天记录")
                        .padding(.top, 25)

                    historyCard
                        .padding(.top, 19)
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 32)
            }
            .onAppear {
                if previewID == nil { previewID = appliedWallpaper }
            }
            .onChange(of: appearance.wallpapers) { _, wallpapers in
                guard let previewID else { return }
                if !wallpapers.contains(previewID) {
                    self.previewID = appliedWallpaper
                }
            }
        }
        .background {
            // The crop finder and brightness samples use the real wallpaper
            // viewport (full screen including safe areas), exactly like the
            // Chat window / assistant Info route.
            Color.clear
                .ignoresSafeArea()
                .onGeometryChange(for: CGSize.self, of: { $0.size }) { wallpaperViewport = $0 }
        }
        .background(Color(uiColor: .systemBackground).ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .photosPicker(isPresented: $showsPhotoPicker, selection: $pickedPhoto, matching: .images)
        .task(id: pickedPhoto) {
            guard let pickedPhoto else { return }
            await importPhoto(pickedPhoto)
        }
        .task(id: showsPhotoPicker ? nil : pendingDraft?.id) {
            guard !showsPhotoPicker, let draft = pendingDraft else { return }
            // Let the native Photos picker finish dismissing before the
            // crop finder is presented (same hand-off as assistant Info).
            do { try await Task.sleep(for: .milliseconds(450)) } catch { return }
            pendingDraft = nil
            finderDraft = draft
        }
        .fullScreenCover(item: $finderDraft) { draft in
            ChatPhotoFinder(draft: draft, assistant: assistant, wallpaperViewport: wallpaperViewport) {
                jpeg, brightness, mode, cropChanged in
                guard let brightness else { throw CocoaError(.fileReadCorruptFile) }
                try appearance.applyWallpaper(jpeg, brightness: brightness, mode: mode,
                                              replacing: draft.wallpaperID, cropChanged: cropChanged)
                previewID = appearance.selection
            }
        }
        .confirmationDialog("删除这张壁纸？", isPresented: Binding(
            get: { deleteTarget != nil },
            set: { if !$0 { deleteTarget = nil } }
        ), titleVisibility: .visible) {
            if let deleteTarget {
                Button("删除", role: .destructive) { deleteWallpaper(deleteTarget) }
            }
            Button("取消", role: .cancel) { deleteTarget = nil }
        } message: {
            Text("删除后，正在使用它的 Chat 背景会恢复默认。")
        }
        .alert(item: $notice) { notice in
            Alert(title: Text(notice.title), message: Text(notice.message),
                  dismissButton: .default(Text("知道了")))
        }
        .accessibilityIdentifier("chat.settings")
    }

    // MARK: Wallpaper card

    private func wallpaperCard(width: CGFloat) -> some View {
        VStack(spacing: 0) {
            Text("当前壁纸")
                .font(.chatPingFang(16, relativeTo: .body))
                .foregroundStyle(Color(uiColor: .systemGray))
                .padding(.top, 14)

            wallpaperCarousel(cardWidth: width)
                .padding(.top, 19)

            pageDots(cardWidth: width)
                .padding(.top, 20)

            wallpaperActions
                .padding(.top, 23)
        }
        .padding(.bottom, 20)
        .background(ChatSettingsCardBackground())
        .clipShape(.rect(cornerRadius: 18))
        .shadow(color: .black.opacity(0.08), radius: 15.5, x: 0, y: 4)
    }

    private func wallpaperCarousel(cardWidth: CGFloat) -> some View {
        let itemWidth = cardWidth * (172 / 361)
        let itemHeight = itemWidth * (365 / 172)
        let spacing = cardWidth * (52 / 361)
        let sideInset = max(0, (cardWidth - itemWidth) / 2)
        return ScrollView(.horizontal) {
            LazyHStack(spacing: spacing) {
                ForEach(appearance.wallpapers) { wallpaper in
                    wallpaperPage(wallpaper, width: itemWidth, height: itemHeight)
                        .id(wallpaper)
                }
            }
            .scrollTargetLayout()
        }
        .contentMargins(.horizontal, sideInset, for: .scrollContent)
        .scrollTargetBehavior(.viewAligned)
        .scrollPosition(id: $previewID, anchor: .center)
        .scrollIndicators(.hidden)
        .frame(height: itemHeight)
        .accessibilityIdentifier("chat.settings.wallpaperCarousel")
    }

    private func wallpaperPage(_ wallpaper: ChatWallpaperID, width: CGFloat, height: CGFloat) -> some View {
        let isApplied = wallpaper == appliedWallpaper
        return Button {
            if previewedWallpaper != wallpaper {
                if reduceMotion { previewID = wallpaper }
                else { withAnimation(.easeOut(duration: 0.2)) { previewID = wallpaper } }
            }
        } label: {
            ChatWallpaperThumbnail(wallpaper: wallpaper, appearance: appearance)
                .frame(width: width, height: height)
                .clipShape(.rect(cornerRadius: 18))
                .contentShape(.rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(wallpaper.title)
        .accessibilityValue(isApplied ? "当前壁纸" : "")
        .accessibilityAddTraits(isApplied ? .isSelected : [])
        .contextMenu {
            if wallpaper.importID != nil {
                Button("删除壁纸", systemImage: "trash", role: .destructive) {
                    deleteTarget = wallpaper
                }
            }
        }
    }

    @ViewBuilder
    private func pageDots(cardWidth: CGFloat) -> some View {
        let wallpapers = appearance.wallpapers
        let count = wallpapers.count
        let dot: CGFloat = 6
        let available = max(0, cardWidth - 40)
        let preferredSpacing: CGFloat = 19
        let fittedSpacing = count > 1
            ? (available - CGFloat(count) * dot) / CGFloat(count - 1)
            : preferredSpacing
        if count > 1, fittedSpacing < 3 {
            // A very large library cannot fit 6 pt dots. Keep the indicator
            // honest with an exact current / total readout instead of clipping.
            Text("\(currentIndex(in: wallpapers) + 1) / \(count)")
                .font(.chatPingFang(11, relativeTo: .caption2))
                .foregroundStyle(Color(uiColor: .systemGray3))
                .frame(minHeight: 10)
                .accessibilityLabel("第 \(currentIndex(in: wallpapers) + 1) 张，共 \(count) 张")
        } else {
            HStack(spacing: min(preferredSpacing, max(0, fittedSpacing))) {
                ForEach(wallpapers) { wallpaper in
                    Circle()
                        .fill(wallpaper == previewedWallpaper
                              ? Color(red: 0, green: 136 / 255, blue: 1)
                              : Color(uiColor: .systemGray3))
                        .frame(width: dot, height: dot)
                }
            }
            .frame(height: 10)
            .opacity(count > 1 ? 1 : 0)
            .accessibilityHidden(true)
        }
    }

    private func currentIndex(in wallpapers: [ChatWallpaperID]) -> Int {
        wallpapers.firstIndex(of: previewedWallpaper) ?? 0
    }

    private var wallpaperActions: some View {
        let isApplied = previewedWallpaper == appliedWallpaper
        return HStack(spacing: 20) {
            Button {
                showsPhotoPicker = true
            } label: {
                HStack(spacing: 3) {
                    Image(systemName: "plus")
                        .font(.system(size: 11, weight: .semibold))
                    Text("添加新壁纸")
                        .font(.chatPingFang(14, relativeTo: .subheadline))
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .frame(minWidth: 107, minHeight: 26)
                .background(Color(red: 0, green: 136 / 255, blue: 1), in: .capsule)
                .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("chat.settings.addWallpaper")

            Button {
                guard !isApplied else { return }
                openWallpaperFinder(previewedWallpaper)
            } label: {
                Text(isApplied ? "已设为壁纸" : "设为壁纸")
                    .font(.chatPingFang(14, relativeTo: .subheadline))
                    .foregroundStyle(isApplied
                                     ? Color(uiColor: .systemGray)
                                     : Color(red: 0, green: 136 / 255, blue: 1))
                    .padding(.horizontal, 12)
                    .frame(minWidth: 107, minHeight: 26)
                    .background(Color(uiColor: .systemGray6), in: .capsule)
                    .contentShape(.capsule)
            }
            .buttonStyle(.plain)
            .disabled(isApplied)
            .accessibilityIdentifier("chat.settings.setWallpaper")
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: Rows

    private var liquidGlassRow: some View {
        Button {
            showsLiquidGlass = true
        } label: {
            HStack(spacing: 12) {
                Text("Liquid Glass")
                    .font(.chatPingFang(16, relativeTo: .body))
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Color(uiColor: .systemGray3))
            }
            .padding(.horizontal, 26)
            .frame(minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(ChatSettingsCardBackground())
        .clipShape(.rect(cornerRadius: 18))
        .shadow(color: .black.opacity(0.08), radius: 15.5, x: 0, y: 4)
        .navigationDestination(isPresented: $showsLiquidGlass) {
            ChatLiquidGlassSettingsView()
        }
        .accessibilityIdentifier("chat.settings.liquidGlass")
    }

    private var historyCard: some View {
        VStack(spacing: 0) {
            ForEach(Array(historyRows.enumerated()), id: \.offset) { index, title in
                if index > 0 {
                    Rectangle()
                        .fill(Color(uiColor: .separator))
                        .frame(height: 0.5)
                        .padding(.horizontal, 17)
                }
                Button {
                    notice = Notice(title: title, message: "“\(title)”尚未接入。")
                } label: {
                    HStack(spacing: 12) {
                        Text(title)
                            .font(.chatPingFang(16, relativeTo: .body))
                            .foregroundStyle(.primary)
                        Spacer(minLength: 0)
                        Text("未接入")
                            .font(.chatPingFang(14, relativeTo: .subheadline))
                            .foregroundStyle(Color(uiColor: .systemGray3))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Color(uiColor: .systemGray3))
                    }
                    .padding(.horizontal, 26)
                    .frame(minHeight: 54.5)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("该功能尚未接入")
            }
        }
        .background(ChatSettingsCardBackground())
        .clipShape(.rect(cornerRadius: 18))
        .shadow(color: .black.opacity(0.08), radius: 15.5, x: 0, y: 4)
    }

    // MARK: Wallpaper flow

    private func openWallpaperFinder(_ wallpaper: ChatWallpaperID) {
        guard let pixels = ChatWallpaperCropSource.image(for: wallpaper, appearance: appearance) else {
            notice = Notice(title: "操作未完成", message: "读取背景失败，请重新选择。")
            return
        }
        finderDraft = ChatPhotoDraft(image: pixels, purpose: .wallpaper, wallpaperID: wallpaper,
                                     appearanceMode: appearance.appearanceMode(for: wallpaper),
                                     initialScene: appearance.scene(for: wallpaper))
    }

    private func importPhoto(_ photo: PhotosPickerItem) async {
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
            pendingDraft = ChatPhotoDraft(image: image, purpose: .wallpaper)
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled else { return }
            notice = Notice(title: "操作未完成", message: "读取照片失败，请重新选择。")
        }
    }

    private func deleteWallpaper(_ wallpaper: ChatWallpaperID) {
        deleteTarget = nil
        do {
            try appearance.removeWallpapers([wallpaper])
            if previewID == wallpaper { previewID = appliedWallpaper }
        } catch {
            notice = Notice(title: "操作未完成", message: "删除背景失败，请再试一次。")
        }
    }
}

// MARK: - Shared settings chrome

/// Figma's circular glass back button + centered title. Native safe areas own
/// the top inset; the 48pt button and 18pt medium title match both frames.
struct ChatSettingsHeader: View {
    let title: String
    let onBack: () -> Void

    var body: some View {
        ZStack {
            Text(title)
                .font(.chatPingFang(18, weight: .medium, relativeTo: .headline))
                .foregroundStyle(.primary)
                .accessibilityAddTraits(.isHeader)
            HStack {
                ChatWindowGlassButton(symbol: "chevron.backward", label: "返回", size: 48) {
                    onBack()
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: 48)
        .padding(.top, 14)
    }
}

struct ChatSettingsSectionTitle: View {
    let title: String

    init(_ title: String) { self.title = title }

    var body: some View {
        Text(title)
            .font(.chatPingFang(18, weight: .medium, relativeTo: .headline))
            .foregroundStyle(Color(uiColor: .systemGray))
    }
}

/// White/light card with Figma's soft shadow; follows system dark appearance.
struct ChatSettingsCardBackground: View {
    var body: some View {
        Color(uiColor: .secondarySystemGroupedBackground)
    }
}
