import SwiftUI

/// Settled diagnostics presentation from a selected conversation.
struct ChatInfoDiagnosticsDetails: View {
    enum Section { case injection, context }

    let data: ChatInfoData
    let section: Section

    private let colors: [Color] = [
        Color(red: 0.94, green: 0.66, blue: 0.71), .chatAccentLightBlue, .orange, .green,
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch section {
            case .injection:
                ChatInfoSectionHeading("请求")
                injectionCard
                ChatInfoSectionHeading("条目处理明细")
                ForEach(data.injectionRecords) { record in
                    ChatInfoDetailRow(title: record.title, subtitle: record.detail)
                }
            case .context:
                ChatInfoSectionHeading("上下文记录")
                contextCard
                ChatInfoSectionHeading("缓存命中率")
                cacheCard
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var injectionCard: some View {
        let summary = data.injection
        let omitted = max(0, summary.retrieved - summary.included)
        return VStack(spacing: 0) {
            dateLabel(summary.requestedAt)
                .frame(maxWidth: .infinity)
                .padding(.bottom, 17)
            metric("检索返回", summary.retrieved, color: colors[0])
            metric("实际加入请求", summary.included, color: colors[0])
            metric("未加入请求", omitted, color: colors[1])
            ratio([summary.included, omitted])
                .padding(.top, 24)
        }
        .padding(.horizontal, 29)
        .padding(.vertical, 23)
        .chatInfoDetailCard()
    }

    private var contextCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            dateLabel(data.contextMeasuredAt)
                .padding(.bottom, 12)
            Text(data.contextLabel)
                .font(.chatPingFang(20, weight: .medium, relativeTo: .body))
                .padding(.bottom, 14)
            ForEach(Array(data.context.enumerated()), id: \.element.id) { index, category in
                metric(category.title, category.count, color: colors[index % colors.count])
            }
            ratio(data.context.map(\.count))
                .padding(.top, 24)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 21)
        .chatInfoDetailCard()
    }

    private var cacheCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(data.cache?.fraction.formatted(.percent.precision(.fractionLength(1))) ?? "未知")
                .font(.chatPingFang(20, weight: .medium, relativeTo: .body))
            if let cache = data.cache {
                metric("缓存输入", cache.hit, color: colors[0])
                metric("未命中", cache.miss, color: colors[1])
                ratio([cache.hit, cache.miss])
            }
        }
        .padding(24)
        .chatInfoDetailCard()
    }

    private func dateLabel(_ date: Date) -> some View {
        Text(date, format: .dateTime.month().day().hour().minute())
            .font(.chatPingFang(14, relativeTo: .subheadline))
            .foregroundStyle(.tertiary)
    }

    private func metric(_ title: String, _ value: Int, color: Color) -> some View {
        HStack(spacing: 8) {
            Circle().fill(color).frame(width: 10, height: 10)
                .accessibilityHidden(true)
            Text(title).font(.chatPingFang(16, relativeTo: .body))
            Spacer(minLength: 8)
            Text(value.formatted())
                .font(.chatPingFang(16, relativeTo: .body))
                .foregroundStyle(.secondary)
        }
        .frame(minHeight: 40)
        .accessibilityElement(children: .combine)
    }

    private func ratio(_ counts: [Int]) -> some View {
        let total = counts.reduce(0.0) { $0 + Double(max(0, $1)) }
        return GeometryReader { geometry in
            if total > 0 {
                HStack(spacing: 0) {
                    ForEach(Array(counts.enumerated()), id: \.offset) { index, count in
                        colors[index % colors.count].frame(width: geometry.size.width * Double(max(0, count)) / total)
                    }
                }
            }
        }
        .frame(height: 12)
        .background(.secondary.opacity(0.12))
        .clipShape(.capsule)
        .accessibilityHidden(true)
    }
}
