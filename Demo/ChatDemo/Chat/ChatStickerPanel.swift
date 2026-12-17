import SwiftUI
import PhotosUI

/// Figma 430:22369: a clear glass panel, four uniform square columns. The
/// first cell imports a custom sticker from the system photo library; imported
/// stickers join the grid (aspectFit, alpha preserved). Tap sends, long-press
/// shows a native context menu with 删除 (library only).
struct ChatStickerPanel: View {
    let bottomInset: CGFloat
    let scene: ChatWallpaperScene
    let onSelect: (ChatSticker) -> Void

    @ObservedObject private var store = ChatStickerStore.shared
    @ObservedObject private var debugSettings = ChatGlassSettings.shared

    @State private var pickedItem: PhotosPickerItem?
    @State private var importFailed = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 13), count: 4)

    var body: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 26) {
                PhotosPicker(selection: $pickedItem, matching: .images) {
                    addCell
                }
                .buttonStyle(.plain)
                .accessibilityLabel("导入自定义贴纸")

                if let sample = ChatSticker.demoSample {
                    stickerCell(sample, isDemo: true)
                }

                ForEach(store.stickers) { sticker in
                    stickerCell(sticker)
                }
            }
            .padding(.horizontal, 19)
            .padding(.top, 37)
            .padding(.bottom, 19)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollClipDisabled()
        .frame(height: 258)
        .padding(.bottom, bottomInset)
        .glassEffect(debugSettings.tintedGlass(for: scene), in: .rect(cornerRadius: 24))
        .onChange(of: pickedItem) { _, item in
            guard let item else { return }
            pickedItem = nil
            Task { await importItem(item) }
        }
        .alert("导入失败", isPresented: $importFailed) {
            Button("知道了", role: .cancel) {}
        } message: {
            Text("无法导入该贴纸，请选择有效的图片。")
        }
        .accessibilityIdentifier("chat.stickers")
    }

    private var addCell: some View {
        RoundedRectangle(cornerRadius: 18)
            .strokeBorder(.white,
                          style: StrokeStyle(lineWidth: 1, dash: [12, 10]))
            .overlay {
                Image(systemName: "plus")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .contentShape(.rect(cornerRadius: 18))
    }

    private func stickerCell(_ sticker: ChatSticker, isDemo: Bool = false) -> some View {
        Button { onSelect(sticker) } label: {
            ZStack {
                if let thumbnail = isDemo ? store.image(for: sticker) : store.thumbnail(for: sticker) {
                    Image(uiImage: thumbnail)
                        .resizable()
                        .scaledToFit()
                } else {
                    RoundedRectangle(cornerRadius: 18)
                        .fill(Color(uiColor: .systemGray).opacity(0.2))
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: .infinity)
            .contentShape(.rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .contextMenu {
            if !isDemo {
                Button(role: .destructive) {
                    store.delete(sticker)
                } label: {
                    Label("删除", systemImage: "trash")
                }
            }
        }
        .accessibilityLabel(sticker.name ?? "自定义贴纸")
        .accessibilityHint(isDemo ? "点按发送" : "点按发送，长按可删除")
        .accessibilityIdentifier("chat.stickers.custom.\(sticker.id.uuidString)")
    }

    private func importItem(_ item: PhotosPickerItem) async {
        guard let data = try? await item.loadTransferable(type: Data.self) else {
            importFailed = true
            return
        }
        if store.importSticker(data) == nil {
            importFailed = true
        }
    }
}
