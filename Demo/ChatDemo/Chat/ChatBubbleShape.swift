import SwiftUI

/// Project-native SwiftUI surface for a chat bubble body plus its optional
/// Figma speech-bubble tail (Issue #222).
///
/// The view that renders this shape lays it out with `tailOutset` extra points
/// below the content frame, so the body keeps exactly the same size and
/// position as a no-tail bubble. A single path is filled/clipped/stroked once:
/// the Liquid Glass backdrop and the tint flow continuously across the body
/// and the tail with no detached triangle or layered image.
struct ChatBubbleShape: Shape {
    var cornerRadii: ChatBubbleCornerRadii
    var tail: ChatBubbleTail

    /// Extra drawing height below the body for the tail lobe.
    var tailOutset: CGFloat {
        switch tail {
        case .none: 0
        case .left: ChatBubbleTailGeometry.depth(radius: cornerRadii.bottomLeading)
        case .right: ChatBubbleTailGeometry.depth(radius: cornerRadii.bottomTrailing)
        }
    }

    func path(in rect: CGRect) -> Path {
        Path(ChatBubbleTailGeometry.path(in: rect, radii: cornerRadii, tail: tail))
    }

    /// The complete drawing bounds when laid out in `bodyBounds`: the body
    /// frame extended downward by the tail lobe. Callers that clip or lift the
    /// bubble (send-morph mask, context-menu preview) use this so the tail is
    /// included without moving the body or content.
    func drawingBounds(for bodyBounds: CGRect) -> CGRect {
        CGRect(x: bodyBounds.minX, y: bodyBounds.minY,
               width: bodyBounds.width, height: bodyBounds.height + tailOutset)
    }
}

/// Context-menu lift silhouette for one bubble (Issue #222).
///
/// The system previews the bubble with `.contentShape(.contextMenuPreview, …)`,
/// whose shape is evaluated inside the bubble's body-sized layout frame. This
/// shape draws the very same `ChatBubbleShape` outline into the extra tail
/// points below that frame, so the lifted preview carries the same tail the
/// resting bubble shows — without touching the body frame.
struct ChatBubblePreviewShape: Shape {
    var cornerRadii: ChatBubbleCornerRadii
    var tail: ChatBubbleTail

    func path(in rect: CGRect) -> Path {
        let bubble = ChatBubbleShape(cornerRadii: cornerRadii, tail: tail)
        return Path(ChatBubbleTailGeometry.path(
            in: bubble.drawingBounds(for: rect), radii: cornerRadii, tail: tail
        ))
    }
}
