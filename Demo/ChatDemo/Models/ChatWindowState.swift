import Foundation

struct ChatWindowState {
    struct Session: Equatable {
        var messages: [ChatMessagePreview] = []
        var draft = ""
        var quote: ChatQuoteDraft?
    }

    private var sessions: [ChatConversationPreview.ID: Session]

    init(transcripts: [ChatConversationPreview.ID: [ChatMessagePreview]] = [:]) {
        sessions = transcripts.mapValues { Session(messages: $0) }
    }

    func messages(for id: String) -> [ChatMessagePreview] { sessions[id]?.messages ?? [] }
    func draft(for id: String) -> String { sessions[id]?.draft ?? "" }
    func quote(for id: String) -> ChatQuoteDraft? { sessions[id]?.quote }

    mutating func setDraft(_ text: String, for id: String) {
        sessions[id, default: Session()].draft = text
    }

    mutating func setQuote(_ quote: ChatQuoteDraft?, for id: String) {
        sessions[id, default: Session()].quote = quote
    }

    func canSend(in id: String) -> Bool {
        !draft(for: id).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    mutating func send(in id: String, at date: Date = .now, messageID: UUID = UUID()) -> ChatMessagePreview? {
        guard canSend(in: id) else { return nil }
        let quoteInfo = quote(for: id).map {
            ChatQuoteInfo(messageID: $0.messageID, snapshot: $0.text,
                          authorName: $0.authorName, isAssistant: $0.isAssistant)
        }
        let message = ChatMessagePreview(id: messageID, conversationID: id, role: .user,
                                         text: draft(for: id), sentAt: date, quote: quoteInfo)
        append(message)
        sessions[id]?.draft = ""
        sessions[id]?.quote = nil
        return message
    }

    mutating func sendPhotos(_ photos: [ChatPhotoAttachment], in id: String, messageID: UUID) {
        guard !photos.isEmpty else { return }
        append(ChatMessagePreview(id: messageID, conversationID: id, role: .user, text: "", sentAt: .now, photos: photos))
    }

    mutating func sendSticker(_ sticker: ChatStickerMessage, in id: String, messageID: UUID) {
        append(ChatMessagePreview(id: messageID, conversationID: id, role: .user, text: "", sentAt: .now, sticker: sticker))
    }

    mutating func append(_ message: ChatMessagePreview) {
        sessions[message.conversationID, default: Session()].messages.append(message)
    }

    mutating func updateProcess(_ steps: [ChatProcessStep], responseID: UUID, in id: String) {
        guard let index = sessions[id]?.messages.firstIndex(where: { $0.responseID == responseID }) else { return }
        sessions[id]?.messages[index].processSteps = steps
    }

    mutating func removeSession(_ id: String) -> [ChatMessagePreview] {
        sessions.removeValue(forKey: id)?.messages ?? []
    }

    mutating func removeMessage(_ message: ChatMessagePreview) {
        sessions[message.conversationID]?.messages.removeAll { $0.id == message.id }
    }

    mutating func recall(_ message: ChatMessagePreview) {
        guard message.role == .user,
              let index = sessions[message.conversationID]?.messages.firstIndex(where: { $0.id == message.id })
        else { return }
        var notice = ChatMessagePreview(id: message.id, conversationID: message.conversationID,
                                        role: .user, text: "", sentAt: message.sentAt)
        notice.recall = ChatMessageRecallInfo(recalledAt: .now)
        sessions[message.conversationID]?.messages[index] = notice
    }

    func resolveQuotedMessage(_ messageID: UUID, snapshot: String, in id: String) -> ChatQuoteResolution {
        guard let message = messages(for: id).first(where: { $0.id == messageID }) else { return .deleted }
        return message.isRecallNotice ? .recalled : .active(snapshot)
    }
}
