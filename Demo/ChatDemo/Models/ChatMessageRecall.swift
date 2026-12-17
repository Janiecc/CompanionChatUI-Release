import Foundation

/// 撤回消息（Issue spec 五）。A recalled outgoing message keeps its identity
/// and position in the transcript, but renders as a centered system notice
/// instead of a bubble. Its message identity and position remain stable.
struct ChatMessageRecallInfo: Equatable {
    let recalledAt: Date

    /// Centered system notice, exactly as specified.
    static let noticeText = "我撤回了一条消息"
}
