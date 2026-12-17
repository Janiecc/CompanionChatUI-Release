import SwiftUI

struct ChatInfoDetailPage<Content: View>: View {
    let title: String
    let onClose: () -> Void
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            ChatInfoDetailTopBar(title: title, onBack: onClose)
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    content
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(16)
            }
            .scrollIndicators(.hidden)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(.systemBackground))
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct ChatInfoDetailTopBar: View {
    let title: String
    var trailingSymbol: String? = nil
    var trailingLabel: String = "更多"
    let onBack: () -> Void
    var onTrailing: (() -> Void)? = nil

    var body: some View {
        ZStack {
            Text(title)
                .font(.chatPingFang(18, weight: .medium))
                .foregroundStyle(Color.primary)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)
            HStack {
                ChatWindowGlassButton(symbol: "chevron.left", label: "返回", size: 48, action: onBack)
                Spacer()
                if let trailingSymbol, let onTrailing {
                    ChatWindowGlassButton(symbol: trailingSymbol, label: trailingLabel, size: 48,
                                          action: onTrailing)
                }
            }
            .padding(.horizontal, 16)
        }
        .frame(height: 48)
        .padding(.top, 13)
    }
}

private struct ChatInfoDetailCard: ViewModifier {
    let radius: CGFloat

    func body(content: Content) -> some View {
        content
            .background(Color(.systemBackground))
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .shadow(color: .black.opacity(0.08), radius: 31, x: 0, y: 4)
    }
}

extension View {
    func chatInfoDetailCard(radius: CGFloat = ChatMetrics.Radius.card) -> some View {
        modifier(ChatInfoDetailCard(radius: radius))
    }
}

/// 18pt medium gray section heading (网关请求 / 条目处理明细 / 上下文记录…).
struct ChatInfoSectionHeading: View {
    let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.chatPingFang(18, weight: .medium, relativeTo: .body))
            .foregroundStyle(Color(.secondaryLabel))
            .frame(minHeight: 22)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Two-line card row (16pt title + 14pt gray subtitle) with a trailing chevron.
struct ChatInfoDetailRow: View {
    let title: String
    let subtitle: String
    var showsChevron = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 5) {
                Text(title)
                    .font(.chatPingFang(16, relativeTo: .body))
                    .foregroundStyle(Color.primary)
                Text(subtitle)
                    .font(.chatPingFang(14, relativeTo: .subheadline))
                    .foregroundStyle(Color(.tertiaryLabel))
            }
            Spacer(minLength: 8)
            if showsChevron {
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color(.tertiaryLabel))
            }
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 67)
        .contentShape(Rectangle())
        .chatInfoDetailCard()
    }
}
