import CoreGraphics
import Foundation

/// Group-aware tail ownership for the Chat speech bubble.
///
/// The tail is a pure function of the existing sender-run boundary: the last
/// message of a run owns the tail, every earlier message in the same run has
/// none. Incoming tails point left, outgoing tails point right. This type does
/// not introduce a second grouping model — callers pass the existing
/// `ChatMessagePreview.endsGroup(at:in:)` result.
enum ChatBubbleTail: String, CaseIterable, Equatable {
    case none
    case left
    case right

    static func ownership(role: ChatMessagePreview.Role, endsGroup: Bool) -> ChatBubbleTail {
        guard endsGroup else { return .none }
        return role == .assistant ? .left : .right
    }
}

/// The four body corner radii, kept independent from the tail so the main
/// bubble frame stays identical in tail and no-tail modes.
struct ChatBubbleCornerRadii: Equatable {
    var topLeading: CGFloat
    var topTrailing: CGFloat
    var bottomTrailing: CGFloat
    var bottomLeading: CGFloat

    /// The accepted incoming bubble body: four 20pt corners. The tail (when
    /// the message ends its group) extends from bottom-leading, so the legacy
    /// square upper-left is no longer needed to express direction. Shared
    /// with the context menu preview and glass samples.
    static let incoming = ChatBubbleCornerRadii(
        topLeading: 20, topTrailing: 20, bottomTrailing: 20, bottomLeading: 20
    )
}

/// Pure vector geometry for the Figma `tail` union (Chat page, node
/// `548:1445`) merged into the existing bubble body outline.
///
/// The published Figma SVG is a 205 × 67 body with a 33.5pt corner radius plus
/// the tail lobe below its bottom edge. Every tail value is normalized against
/// that corner radius, so the same silhouette scales to the app's 18–22pt
/// bubble corners without changing the bubble body or its content layout.
enum ChatBubbleTailGeometry {
    /// Raw Figma reference geometry (SVG viewBox 205 × 79, body height 67).
    private enum Reference {
        static let radius: CGFloat = 33.5
        static let bodyWidth: CGFloat = 205
        static let bodyHeight: CGFloat = 67

        /// Join with the trailing corner arc (the union cut the arc here).
        static let sideAttachment = CGPoint(x: 191.663, y: 60.252)
        /// Far tip of the tail.
        static let tip = CGPoint(x: 188, y: 78.7393)
        /// Join with the straight bottom edge.
        static let baseAttachment = CGPoint(x: 157.843, y: 67)
        /// Cubic controls for side → tip.
        static let control1 = CGPoint(x: 184.868, y: 66.2223)
        static let control2 = CGPoint(x: 177.571, y: 69.0862)
        /// Cubic controls for tip → base.
        static let control3 = CGPoint(x: 173.929, y: 77.564)
        static let control4 = CGPoint(x: 165.403, y: 73.3389)
    }

    // Horizontal insets measured in corner radii from the trailing edge.
    static let sideInsetRatio = (Reference.bodyWidth - Reference.sideAttachment.x) / Reference.radius
    static let tipInsetRatio = (Reference.bodyWidth - Reference.tip.x) / Reference.radius
    static let baseInsetRatio = (Reference.bodyWidth - Reference.baseAttachment.x) / Reference.radius

    // Vertical offsets in corner radii, positive = above the body bottom.
    static let sideLiftRatio = (Reference.bodyHeight - Reference.sideAttachment.y) / Reference.radius
    static let tipDepthRatio = (Reference.tip.y - Reference.bodyHeight) / Reference.radius
    static let control1LiftRatio = (Reference.bodyHeight - Reference.control1.y) / Reference.radius
    static let control2LiftRatio = (Reference.bodyHeight - Reference.control2.y) / Reference.radius
    static let control3LiftRatio = (Reference.bodyHeight - Reference.control3.y) / Reference.radius
    static let control4LiftRatio = (Reference.bodyHeight - Reference.control4.y) / Reference.radius

    static let control1InsetRatio = (Reference.bodyWidth - Reference.control1.x) / Reference.radius
    static let control2InsetRatio = (Reference.bodyWidth - Reference.control2.x) / Reference.radius
    static let control3InsetRatio = (Reference.bodyWidth - Reference.control3.x) / Reference.radius
    static let control4InsetRatio = (Reference.bodyWidth - Reference.control4.x) / Reference.radius

    /// How far the tail hangs below the bubble body for a given body corner
    /// radius. Zero when there is no tail.
    static func depth(radius: CGFloat) -> CGFloat {
        max(0, radius) * tipDepthRatio
    }

    /// The resting body and optional tail share one filled path.
    static func path(in rect: CGRect,
                     radii: ChatBubbleCornerRadii,
                     tail: ChatBubbleTail) -> CGPath {
        let width = max(0, rect.width)
        let totalHeight = max(0, rect.height)
        guard width > 0, totalHeight > 0 else { return CGMutablePath() }

        let requestedRadius = tail == .left ? radii.bottomLeading
            : (tail == .right ? radii.bottomTrailing : 0)
        let requestedDepth = tail == .none ? 0 : depth(radius: requestedRadius)
        let bodyHeight = totalHeight - requestedDepth
        // A zero-height body is not a bubble; draw nothing rather than a
        // stray capsule made of the reserved tail outset.
        guard bodyHeight > 0 else { return CGMutablePath() }
        // Issue #222: the active multiline reveal draws the same silhouette at
        // the CURRENT visible body height. Keep the Figma tail attached even
        // while that body is still shorter than a full corner radius; the
        // clamped corner radius scales the lobe down smoothly and reaches the
        // exact settled tail again as soon as the body can fit the radius.
        let usesTail = tail != .none && requestedRadius >= 1
        let tailDepth = usesTail ? requestedDepth : 0
        let body = max(0, totalHeight - tailDepth)
        guard body > 0 else { return CGMutablePath() }

        let limit = min(width, body) / 2
        let tl = clamp(radii.topLeading, upper: limit)
        let tr = clamp(radii.topTrailing, upper: limit)
        let br = clamp(radii.bottomTrailing, upper: limit)
        let bl = clamp(radii.bottomLeading, upper: limit)
        let drawnTail: ChatBubbleTail = usesTail ? tail : .none

        let path = CGMutablePath()
        let halfPi = CGFloat.pi / 2

        // Top-left corner, then the top edge.
        if tl > 0 {
            path.move(to: CGPoint(x: 0, y: tl))
            path.addArc(center: CGPoint(x: tl, y: tl), radius: tl,
                        startAngle: .pi, endAngle: 1.5 * .pi, clockwise: false)
        } else {
            path.move(to: .zero)
        }
        path.addLine(to: CGPoint(x: width - tr, y: 0))
        if tr > 0 {
            path.addArc(center: CGPoint(x: width - tr, y: tr), radius: tr,
                        startAngle: 1.5 * .pi, endAngle: 2 * .pi, clockwise: false)
        }

        switch drawnTail {
        case .right:
            // Trailing edge into the corner arc, stopping exactly where the
            // Figma tail union leaves it.
            path.addLine(to: CGPoint(x: width, y: body - br))
            let angle = atan2((1 - sideLiftRatio) * br, (1 - sideInsetRatio) * br)
            path.addArc(center: CGPoint(x: width - br, y: body - br), radius: br,
                        startAngle: 0, endAngle: angle, clockwise: false)
            let tip = rightPoint(width: width, body: body, radius: br,
                                 inset: tipInsetRatio, lift: -tipDepthRatio)
            let base = rightPoint(width: width, body: body, radius: br,
                                  inset: baseInsetRatio, lift: 0)
            path.addCurve(to: tip,
                          control1: rightPoint(width: width, body: body, radius: br,
                                               inset: control1InsetRatio, lift: control1LiftRatio),
                          control2: rightPoint(width: width, body: body, radius: br,
                                               inset: control2InsetRatio, lift: control2LiftRatio))
            path.addCurve(to: base,
                          control1: rightPoint(width: width, body: body, radius: br,
                                               inset: control3InsetRatio, lift: control3LiftRatio),
                          control2: rightPoint(width: width, body: body, radius: br,
                                               inset: control4InsetRatio, lift: control4LiftRatio))
            path.addLine(to: CGPoint(x: bl, y: body))

        case .left:
            // Trailing side and full bottom-right corner first: the left tail
            // mirrors the Figma silhouette.
            path.addLine(to: CGPoint(x: width, y: body - br))
            if br > 0 {
                path.addArc(center: CGPoint(x: width - br, y: body - br), radius: br,
                            startAngle: 0, endAngle: halfPi, clockwise: false)
            }
            let base = CGPoint(x: baseInsetRatio * bl, y: body)
            path.addLine(to: base)
            let tip = CGPoint(x: tipInsetRatio * bl, y: body + tipDepthRatio * bl)
            let side = CGPoint(x: sideInsetRatio * bl, y: body - sideLiftRatio * bl)
            // bottom edge → tip (reverse of the Figma tip → base curve)
            path.addCurve(to: tip,
                          control1: CGPoint(x: control4InsetRatio * bl,
                                            y: body - control4LiftRatio * bl),
                          control2: CGPoint(x: control3InsetRatio * bl,
                                            y: body - control3LiftRatio * bl))
            // tip → side attachment (reverse of the Figma side → tip curve)
            path.addCurve(to: side,
                          control1: CGPoint(x: control2InsetRatio * bl,
                                            y: body - control2LiftRatio * bl),
                          control2: CGPoint(x: control1InsetRatio * bl,
                                            y: body - control1LiftRatio * bl))
            let angle = atan2((1 - sideLiftRatio) * bl, -(1 - sideInsetRatio) * bl)
            path.addArc(center: CGPoint(x: bl, y: body - bl), radius: bl,
                        startAngle: angle, endAngle: .pi, clockwise: false)

        case .none:
            path.addLine(to: CGPoint(x: width, y: body - br))
            if br > 0 {
                path.addArc(center: CGPoint(x: width - br, y: body - br), radius: br,
                            startAngle: 0, endAngle: halfPi, clockwise: false)
            }
            path.addLine(to: CGPoint(x: bl, y: body))
        }

        // Bottom-left corner and the left edge back to the start.
        if drawnTail != .left {
            if bl > 0 {
                path.addArc(center: CGPoint(x: bl, y: body - bl), radius: bl,
                            startAngle: halfPi, endAngle: .pi, clockwise: false)
            } else {
                path.addLine(to: CGPoint(x: 0, y: body))
            }
        }
        path.addLine(to: CGPoint(x: 0, y: tl))
        path.closeSubpath()
        return path
    }

    private static func rightPoint(width: CGFloat, body: CGFloat, radius: CGFloat,
                                   inset: CGFloat, lift: CGFloat) -> CGPoint {
        CGPoint(x: width - inset * radius, y: body - lift * radius)
    }

    private static func clamp(_ value: CGFloat, upper: CGFloat) -> CGFloat {
        min(max(0, value), max(0, upper))
    }
}
