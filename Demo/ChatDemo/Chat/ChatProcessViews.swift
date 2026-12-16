import ChatMotion
import SwiftUI

struct ChatProcessRows: View {
    let steps: [ChatProcessStep]
    let turnID: UUID
    var animatesInsertion = false
    let onDetail: ((ChatProcessRequest) -> Void)?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ForEach(steps) { step in
            if animatesInsertion {
                GavanieMotionProvider.revealStep(reduceMotion: reduceMotion) { stepButton(step) }
            } else {
                stepButton(step)
            }
        }
    }

    @ViewBuilder private func stepButton(_ step: ChatProcessStep) -> some View {
        if let onDetail {
            Button { onDetail(ChatProcessRequest(turnID: turnID, kind: step.kind)) } label: { label(step) }
                .buttonStyle(.plain)
                .accessibilityHint(step.kind == .thought ? "查看本轮 Mock 思考摘要" : "查看本轮工具调用详情")
                .accessibilityIdentifier(step.kind == .thought ? "chat.thoughtProcess" : "chat.toolCalling")
        } else {
            label(step)
        }
    }

    private func label(_ step: ChatProcessStep) -> some View {
        HStack(spacing: 4) {
            if step.kind == .thought {
                GavanieMotionProvider.thoughtClock(running: step.running) {
                    Image(systemName: "clock.arrow.trianglehead.2.counterclockwise.rotate.90")
                }
                Text("Thought Process")
            } else {
                Image(systemName: "wrench.adjustable")
                Text("tool calling")
            }
            Text("Mock")
        }
        .font(.chatPingFang(12, relativeTo: .caption))
        .foregroundStyle(.white.opacity(0.7))
        .shadow(color: .black.opacity(0.8), radius: 2)
        .fixedSize(horizontal: false, vertical: true)
        .frame(minHeight: 22)
        .contentShape(Rectangle())
    }
}

struct ChatProcessDetail: View {
    let request: ChatProcessRequest
    let source: any ChatDataSource
    let conversationID: String

    @Environment(\.dismiss) private var dismiss
    @State private var retained: ChatProcessStep?

    private var step: ChatProcessStep? {
        let live = source.activeTurns(in: conversationID).first(where: { $0.id == request.turnID })?.steps
        let formal = source.transcript(for: conversationID).first(where: { $0.responseID == request.turnID })?.processSteps
        return (live ?? formal)?.first(where: { $0.kind == request.kind }) ?? retained
    }

    var body: some View {
        let display = step
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(request.kind == .thought ? "Thought Process" : "Tool Calling")
                        .font(.chatPingFang(17, weight: .semibold, relativeTo: .headline))
                    Text(request.kind == .thought ? "本轮公开思考 · Mock" : "本地工具调用 · Mock")
                        .font(.chatPingFang(12, relativeTo: .caption))
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button { dismiss() } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 28, height: 28)
                        .background(.quaternary.opacity(0.6), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("关闭")
            }
            .padding(.horizontal, 20)
            .padding(.top, 22)
            .padding(.bottom, 12)
            Divider()
            ScrollView {
                if let display {
                    ChatProcessTimelineNode(step: display)
                        .padding(20)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: display, initial: true) { _, value in
            if let value { retained = value }
        }
        .accessibilityIdentifier("chat.agentDetail.sheet")
        .presentationDetents([.medium, .large])
    }
}

private struct ChatProcessTimelineNode: View {
    let step: ChatProcessStep
    @State private var expanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Group {
                if step.kind == .thought {
                    GavanieMotionProvider.thoughtClock(running: step.running) {
                        Image(systemName: "clock.arrow.trianglehead.2.counterclockwise.rotate.90")
                    }
                } else {
                    Image(systemName: "wrench.adjustable")
                }
            }
            .font(.system(size: 15))
            .foregroundStyle(.secondary)
            .frame(width: 22, height: 22)
            .padding(.top, 13)

            VStack(alignment: .leading, spacing: 4) {
                if step.kind == .thought {
                    Text(step.detail)
                        .font(.chatPingFang(15, weight: .medium, relativeTo: .body))
                } else {
                    Button {
                        withAnimation(reduceMotion ? nil : .default) { expanded.toggle() }
                    } label: {
                        HStack(spacing: 8) {
                            Text(step.title)
                                .font(.chatPingFang(15, weight: .medium, relativeTo: .body))
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.tertiary)
                                .rotationEffect(.degrees(expanded ? 180 : 0))
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityValue(expanded ? "已展开" : "已折叠")
                    Label(step.running ? "进行中" : "已完成", systemImage: step.running ? "hourglass" : "checkmark")
                        .font(.chatPingFang(12, relativeTo: .caption))
                        .foregroundStyle(.secondary)
                    if expanded {
                        if let params = step.parameterSummary { detailLine("参数", params) }
                        detailLine("结果", step.detail)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
        }
    }

    private func detailLine(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text(label).foregroundStyle(.secondary)
            Text(value).fixedSize(horizontal: false, vertical: true)
        }
        .font(.chatPingFang(13, relativeTo: .footnote))
    }
}
