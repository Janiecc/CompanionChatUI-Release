import ChatMotion
import SwiftUI

struct ChatPhotoMessageView: View {
    let photos: [ChatPhotoAttachment]
    let maxWidth: CGFloat
    let onOpen: ((ChatPhotoViewerRequest) -> Void)?

    private var width: CGFloat { min(240, maxWidth) }

    private var height: CGFloat {
        guard photos.count == 1, let photo = photos.first else { return width * 1.12 }
        return min(300, max(100, width * CGFloat(photo.pixelHeight) / CGFloat(max(1, photo.pixelWidth))))
    }

    var body: some View {
        if let onOpen, !photos.isEmpty, GavanieMotionProvider.isAdvancedAvailable {
            GavanieMotionProvider.photoDeck(ids: photos.map(\.id),
                                            size: CGSize(width: width, height: height),
                                            onOpen: { onOpen(ChatPhotoViewerRequest(photos: photos, index: $0)) }) { index, size in
                if photos.indices.contains(index) {
                    card(photos[index], size: size)
                }
            }
        } else if let onOpen {
            Button { onOpen(ChatPhotoViewerRequest(photos: photos, index: 0)) } label: { cards }
                .buttonStyle(.plain)
                .accessibilityLabel(photos.count == 1 ? "照片" : "\(photos.count) 张照片")
        } else {
            cards
        }
    }

    private var cards: some View {
        let visible = Array(photos.prefix(3).enumerated()).reversed()
        let inset = photos.count > 1 ? 14.0 : 0
        return ZStack(alignment: .topLeading) {
            ForEach(Array(visible), id: \.element.id) { index, photo in
                card(photo, size: CGSize(width: width - inset, height: height - inset))
                    .offset(x: CGFloat(index) * 6, y: CGFloat(index) * 7)
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .contentShape(.rect(cornerRadius: 18))
    }

    private func card(_ photo: ChatPhotoAttachment, size: CGSize) -> some View {
        Image(uiImage: ChatPhotoImages.thumbnail(photo))
            .resizable()
            .scaledToFill()
            .frame(width: size.width, height: size.height)
            .clipShape(.rect(cornerRadius: 18))
    }
}
