import Foundation

struct ChatConversationPreview: Identifiable, Equatable {
    let id: String
    var title: String
    var lastMessagePreview: String
    var timestampDisplay: String
    var hasUnread: Bool
    var isMuted = false
    var isPinned = false
}

struct ChatHomeState {
    private(set) var conversations: [ChatConversationPreview]

    mutating func createConversation() -> ChatConversationPreview.ID {
        let conversation = ChatConversationPreview(
            id: UUID().uuidString,
            title: "新对话",
            lastMessagePreview: "新会话",
            timestampDisplay: "刚刚",
            hasUnread: false
        )
        conversations.insert(conversation, at: 0)
        return conversation.id
    }

    /// Returns false for stale/deleted identities; no navigation should follow.
    mutating func open(_ id: ChatConversationPreview.ID) -> Bool {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return false }
        conversations[index].hasUnread = false
        return true
    }

    mutating func toggleMute(_ id: ChatConversationPreview.ID) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].isMuted.toggle()
    }

    mutating func togglePinned(_ id: ChatConversationPreview.ID) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].isPinned.toggle()
    }

    mutating func toggleUnread(_ id: ChatConversationPreview.ID) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].hasUnread.toggle()
    }

    mutating func delete(_ id: ChatConversationPreview.ID) {
        conversations.removeAll { $0.id == id }
    }

    mutating func updatePreview(_ id: ChatConversationPreview.ID, text: String, timestamp: String) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].lastMessagePreview = text
        conversations[index].timestampDisplay = timestamp
    }

    mutating func rename(_ id: ChatConversationPreview.ID, to title: String) {
        guard let index = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[index].title = title
    }
}
