import SwiftUI

enum ChatPhotoPurpose { case wallpaper, avatar }

struct ChatPhotoDraft: Identifiable {
    let id = UUID()
    let image: CGImage
    let purpose: ChatPhotoPurpose
    var wallpaperID: ChatWallpaperID? = nil
    var appearanceMode: ChatWallpaperAppearanceMode = .automatic
    var initialScene: ChatWallpaperScene = .deepBlue

    var pixelSize: CGSize { CGSize(width: image.width, height: image.height) }
}

struct ChatPhotoFinder: View {
    let draft: ChatPhotoDraft
    let assistant: ChatParticipantPreview
    let wallpaperViewport: CGSize
    let onSave: (Data, ChatWallpaperBrightness?, ChatWallpaperAppearanceMode, Bool) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var debugSettings = ChatGlassSettings.shared
    @State private var crop = ChatPhotoCrop()
    @GestureState private var gesture = Adjustment()
    @State private var pendingCrop: CGRect?
    @State private var showsError = false

    @State private var appearanceMode: ChatWallpaperAppearanceMode
    @State private var automaticScene: ChatWallpaperScene

    init(draft: ChatPhotoDraft, assistant: ChatParticipantPreview, wallpaperViewport: CGSize,
         onSave: @escaping (Data, ChatWallpaperBrightness?, ChatWallpaperAppearanceMode, Bool) throws -> Void) {
        self.draft = draft
        self.assistant = assistant
        self.wallpaperViewport = wallpaperViewport
        self.onSave = onSave
        _appearanceMode = State(initialValue: draft.appearanceMode)
        _automaticScene = State(initialValue: draft.initialScene)
    }

    private var previewScene: ChatWallpaperScene { appearanceMode.scene ?? automaticScene }

    private struct Adjustment {
        var magnification: CGFloat = 1
        var translation: CGSize = .zero
    }

    var body: some View {
        GeometryReader { geometry in
            let insets = geometry.safeAreaInsets
            let canvas = CGSize(width: geometry.size.width + insets.leading + insets.trailing,
                                height: geometry.size.height + insets.top + insets.bottom)
            let diameter = min(canvas.width * 0.74, canvas.height * 0.62)
            let viewport = editsAvatar ? CGSize(width: diameter, height: diameter) : canvas
            let visible = crop.adjusted(image: draft.pixelSize, viewport: viewport,
                                        magnification: gesture.magnification, translation: gesture.translation)
                .sourceRect(image: draft.pixelSize, viewport: viewport)
            ZStack(alignment: .top) {
                if !editsAvatar {
                    conversationPreview(width: geometry.size.width)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background {
                if editsAvatar {
                    avatarPreview(visible, viewport: viewport, canvas: canvas).ignoresSafeArea()
                } else {
                    photograph(visible, viewport: viewport)
                        .frame(width: canvas.width, height: canvas.height)
                        .clipped()
                        .ignoresSafeArea()
                }
            }
            .contentShape(Rectangle())
            .overlay(alignment: .top) { controls(cropRect: visible) }
            .overlay(alignment: .bottom) {
                if !editsAvatar { appearanceFilter.padding(.bottom, 22) }
            }
            .simultaneousGesture(cropGesture(viewport: viewport), isEnabled: editsAvatar && pendingCrop == nil)
            .simultaneousGesture(wallpaperZoom(viewport: viewport).exclusively(before: filterSwipe),
                                 isEnabled: !editsAvatar && pendingCrop == nil)
            .task(id: visible) {
                guard !editsAvatar else { return }
                let image = draft.image
                let aspectRatio = viewport.width / viewport.height
                let result = await Task.detached(priority: .userInitiated) {
                    guard let cropped = image.cropping(to: visible.integral) else { return nil as ChatWallpaperBrightness? }
                    return ChatWallpaperBrightness.analyze(image: cropped, viewportAspectRatio: aspectRatio)
                }.value
                guard !Task.isCancelled, let result else { return }
                if let id = draft.wallpaperID, id.importID == nil, crop == ChatPhotoCrop() {
                    automaticScene = id.defaultScene
                } else {
                    automaticScene = result.scene
                }
            }
        }
        .preferredColorScheme(.dark)
        .accessibilityIdentifier(editsAvatar ? "chat.avatar.finder" : "chat.wallpaper.finder")
        .task(id: pendingCrop) {
            guard let pendingCrop else { return }
            await save(pendingCrop)
        }
        .alert(editsAvatar ? "无法保存头像" : "无法保存背景", isPresented: $showsError) {
            Button("好", role: .cancel) { }
        } message: { Text("请调整取景后再试一次。") }
    }

    @ViewBuilder private func photograph(_ visible: CGRect, viewport: CGSize) -> some View {
        if visible.width > 0 {
            let scale = viewport.width / visible.width
            Image(decorative: draft.image, scale: 1, orientation: .up)
                .resizable()
                .frame(width: draft.pixelSize.width * scale, height: draft.pixelSize.height * scale)
                .offset(x: (draft.pixelSize.width / 2 - visible.midX) * scale,
                        y: (draft.pixelSize.height / 2 - visible.midY) * scale)
        }
    }

    private var editsAvatar: Bool { draft.purpose == .avatar }

    private func avatarPreview(_ visible: CGRect, viewport: CGSize, canvas: CGSize) -> some View {
        Color.black
            .frame(width: canvas.width, height: canvas.height)
            .overlay { photograph(visible, viewport: viewport) }
            .overlay {
                Path { path in
                    path.addRect(CGRect(origin: .zero, size: canvas))
                    path.addEllipse(in: CGRect(x: (canvas.width - viewport.width) / 2,
                                               y: (canvas.height - viewport.height) / 2,
                                               width: viewport.width, height: viewport.height))
                }
                .fill(.black.opacity(0.54), style: FillStyle(eoFill: true))
            }
            .clipped()
            .accessibilityHidden(true)
    }

    private func controls(cropRect: CGRect) -> some View {
        HStack {
            ChatWindowGlassButton(symbol: "xmark", label: "取消取景", size: 44,
                                  glass: editsAvatar ? .regular : debugSettings.tintedGlass(for: previewScene),
                                  iconColor: editsAvatar ? .white : previewScene.wallpaperForeground) {
                pendingCrop = nil
                dismiss()
            }
            Spacer()
            ChatWindowGlassButton(symbol: "checkmark", label: editsAvatar ? "保存头像" : "保存背景", size: 44,
                                  glass: editsAvatar ? .regular : .regular.tint(.blue), iconColor: .white) {
                pendingCrop = cropRect
            }
            .disabled(cropRect.isEmpty || pendingCrop != nil)
        }
        .overlay {
            if editsAvatar {
                Text("移动和缩放")
                    .font(.chatPingFang(17, weight: .semibold, relativeTo: .headline))
                    .foregroundStyle(.white)
                    .accessibilityAddTraits(.isHeader)
                    .allowsHitTesting(false)
                    .padding(.horizontal, 50)
            }
        }
        .padding(.horizontal, editsAvatar ? 22 : 16)
        .padding(.top, editsAvatar ? 16 : 3)
    }

    private func conversationPreview(width: CGFloat) -> some View {
        VStack(spacing: 0) {
            VStack(spacing: -5) {
                ChatWindowAvatar(participant: assistant, size: 60).zIndex(1)
                ChatWindowName(name: assistant.name, scene: previewScene)
            }
            .padding(.top, 3)
            outgoing.frame(width: width * 0.57, height: 60)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 25)
            incoming.frame(width: width * 0.21, height: 40)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 27)
            incoming.frame(width: width * 0.43, height: 40)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 23)
            incoming.frame(width: width * 0.64, height: 60)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 3)
            outgoing.frame(width: width * 0.64, height: 60)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .padding(.top, 27)
        }
        .padding(.horizontal, 20)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var outgoing: some View { ChatOutgoingBubbleSurface() }
    private var incoming: some View { ChatIncomingBubbleSurface(scene: previewScene) }

    private var appearanceFilter: some View {
        VStack(spacing: 14) {
            Text(filterTitle)
                .font(.chatPingFang(17, weight: .medium, relativeTo: .body))
            HStack(spacing: 9) {
                ForEach(ChatWallpaperAppearanceMode.allCases, id: \.self) { mode in
                    Button {
                        setAppearanceMode(mode)
                    } label: {
                        Circle()
                            .fill(.white.opacity(mode == appearanceMode ? 1 : 0.35))
                            .frame(width: 7, height: 7)
                            .frame(width: 24, height: 24)
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(mode.title)
                    .accessibilityAddTraits(mode == appearanceMode ? .isSelected : [])
                }
            }
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.35), radius: 3)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("气泡明暗")
        .accessibilityValue(filterTitle)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: moveFilter(by: 1)
            case .decrement: moveFilter(by: -1)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("chat.wallpaper.appearance")
        .disabled(pendingCrop != nil)
    }

    private var filterTitle: String {
        switch appearanceMode {
        case .automatic: "自动"
        case .light: "浅色"
        case .dark: "深色"
        }
    }

    private func setAppearanceMode(_ mode: ChatWallpaperAppearanceMode) {
        withAnimation(.easeInOut(duration: 0.18)) { appearanceMode = mode }
    }

    private func moveFilter(by step: Int) {
        let modes = ChatWallpaperAppearanceMode.allCases
        guard let index = modes.firstIndex(of: appearanceMode) else { return }
        setAppearanceMode(modes[min(max(index + step, 0), modes.count - 1)])
    }

    private var filterSwipe: some Gesture {
        DragGesture(minimumDistance: 30)
            .onEnded { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                moveFilter(by: value.translation.width < 0 ? 1 : -1)
            }
    }

    private func wallpaperZoom(viewport: CGSize) -> some Gesture {
        MagnifyGesture()
            .updating($gesture) { value, state, _ in
                state.magnification = value.magnification
            }
            .onEnded { value in
                crop = crop.adjusted(image: draft.pixelSize, viewport: viewport,
                                     magnification: value.magnification, translation: .zero)
            }
    }

    private func cropGesture(viewport: CGSize) -> some Gesture {
        MagnifyGesture().simultaneously(with: DragGesture(minimumDistance: 3))
            .updating($gesture) { value, state, _ in
                if let magnification = value.first?.magnification { state.magnification = magnification }
                if let translation = value.second?.translation { state.translation = translation }
            }
            .onEnded { value in
                crop = crop.adjusted(image: draft.pixelSize, viewport: viewport,
                                     magnification: value.first?.magnification ?? 1,
                                     translation: value.second?.translation ?? .zero)
            }
    }

    private func save(_ rect: CGRect) async {
        let image = draft.image
        let size = draft.pixelSize
        let avatar = editsAvatar
        let wallpaperAspectRatio = ChatWallpaperBrightness.aspectRatio(of: wallpaperViewport)
        let result = await Task.detached(priority: .userInitiated) { () -> (Data, ChatWallpaperBrightness?)? in
            let bounds = CGRect(origin: .zero, size: size)
            let pixels = avatar ? ChatPhotoCrop.squarePixelRect(rect, in: bounds) : rect.integral.intersection(bounds)
            guard let cropped = image.cropping(to: pixels),
                  let jpeg = ChatPhotoImport.jpeg(from: cropped, maxDimension: avatar ? 768 : nil)
            else { return nil }
            if avatar { return (jpeg, nil) }

            let aspectRatio = wallpaperAspectRatio ?? pixels.width / pixels.height
            let brightness = ChatWallpaperBrightness.analyze(jpeg, viewportAspectRatio: aspectRatio)
            return (jpeg, brightness)
        }.value
        guard !Task.isCancelled, pendingCrop == rect else { return }
        do {
            guard let (jpeg, brightness) = result else { throw CocoaError(.fileReadCorruptFile) }
            try onSave(jpeg, brightness, appearanceMode, crop != ChatPhotoCrop())
            dismiss()
        } catch {
            pendingCrop = nil
            showsError = true
        }
    }
}
