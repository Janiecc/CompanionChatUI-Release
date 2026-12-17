import Foundation
import Observation

@MainActor
protocol ChatDataSource: AnyObject, Observable {
    var conversations: [ChatConversationPreview] { get }
    func createConversation() -> String
    func open(_ id: String) -> Bool
    func rename(_ id: String, to title: String)
    func deleteConversation(_ id: String)
    func toggleMuted(_ id: String)
    func togglePinned(_ id: String)
    func toggleUnread(_ id: String)
    func transcript(for id: String) -> [ChatMessagePreview]
    func draft(for id: String) -> String
    func setDraft(_ text: String, for id: String)
    func quote(for id: String) -> ChatQuoteDraft?
    func setQuote(_ quote: ChatQuoteDraft?, for id: String)
    func activeTurns(in id: String) -> [ChatProcessTurn]
    func acknowledgedMessages(in id: String) -> Set<UUID>
    func sendText(in id: String, messageID: UUID, at date: Date, waitsForAnimation: Bool)
    func sendAnimationFinished(_ messageID: UUID, in id: String)
    func sendPhotos(_ photos: [ChatPhotoAttachment], in id: String, messageID: UUID)
    func sendSticker(_ sticker: ChatStickerMessage, in id: String, messageID: UUID)
    func delete(_ message: ChatMessagePreview)
    func recall(_ message: ChatMessagePreview)
    func info(for id: String) -> ChatInfoData
    func refreshInfoCache(for id: String) async
    func selectModel(_ selection: ChatInfoData.ModelSelection)
}

@MainActor
@Observable
final class DemoChatDataSource: ChatDataSource {
    private var home: ChatHomeState
    private var window: ChatWindowState
    private var turns: [String: [ChatProcessTurn]] = [:]
    private var acknowledged: [String: Set<UUID>] = [:]
    @ObservationIgnored private var replyGates: [String: ChatReplyGate] = [:]
    @ObservationIgnored private var quietTasks: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var acknowledgementTasks: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored private var replyTasks: [UUID: Task<Void, Never>] = [:]
    @ObservationIgnored private var deferredReplies: [String: ChatMessagePreview] = [:]
    private var refreshedCacheConversations: Set<String> = []
    private let sampleMeasuredAt = Date.now
    private var selection = ChatInfoData.ModelSelection(model: DemoChatDataSource.models[0], quality: "标准")

    private static let models = [
        ChatInfoData.Model(id: "everyday", displayName: "Demo Everyday", qualityOptions: ["标准", "深入"]),
        ChatInfoData.Model(id: "quick", displayName: "Demo Quick", qualityOptions: ["标准"]),
    ]

    init() {
        let base = Date.now.addingTimeInterval(-120)
        let first = "weekend"
        let second = "plants"
        func message(_ id: String, _ role: ChatMessagePreview.Role, _ text: String, _ offset: Double,
                     photos: [ChatPhotoAttachment] = []) -> ChatMessagePreview {
            ChatMessagePreview(id: UUID(), conversationID: id, role: role, text: text,
                               sentAt: base.addingTimeInterval(offset), photos: photos)
        }
        let transcripts = [
            first: [
                message(first, .assistant, "周末想去哪里走走？", 0),
                message(first, .assistant, "河边这个季节很舒服。", 3),
                message(first, .user, "听上去不错！", 15),
                message(first, .assistant, "可以带上野餐垫。", 30),
                message(first, .assistant, "", 36, photos: [.demoSample]),
                message(first, .user, "☀️🌿", 47),
            ],
            second: [message(second, .assistant, "给窗边的植物浇点水吧。", 0)],
        ]
        home = ChatHomeState(conversations: [
            ChatConversationPreview(id: first, title: "周末散步", lastMessagePreview: "☀️🌿",
                                    timestampDisplay: ChatMessagePreview.timestampString(from: base), hasUnread: true),
            ChatConversationPreview(id: second, title: "窗边植物", lastMessagePreview: "给窗边的植物浇点水吧。",
                                    timestampDisplay: ChatMessagePreview.timestampString(from: base), hasUnread: false),
        ])
        window = ChatWindowState(transcripts: transcripts)
    }

    var conversations: [ChatConversationPreview] {
        home.conversations.filter(\.isPinned) + home.conversations.filter { !$0.isPinned }
    }
    func createConversation() -> String { home.createConversation() }
    func open(_ id: String) -> Bool { home.open(id) }
    func rename(_ id: String, to title: String) {
        let title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !title.isEmpty { home.rename(id, to: title) }
    }
    func toggleMuted(_ id: String) { home.toggleMute(id) }
    func togglePinned(_ id: String) { home.togglePinned(id) }
    func toggleUnread(_ id: String) { home.toggleUnread(id) }
    func deleteConversation(_ id: String) {
        let messages = window.removeSession(id)
        for message in messages {
            acknowledgementTasks.removeValue(forKey: message.id)?.cancel()
            replyTasks.removeValue(forKey: message.id)?.cancel()
        }
        quietTasks.removeValue(forKey: id)?.cancel()
        replyGates[id] = nil
        deferredReplies[id] = nil
        refreshedCacheConversations.remove(id)
        turns[id] = nil
        acknowledged[id] = nil
        messages.forEach(removeMedia)
        home.delete(id)
    }

    func transcript(for id: String) -> [ChatMessagePreview] { window.messages(for: id) }
    func draft(for id: String) -> String { window.draft(for: id) }
    func setDraft(_ text: String, for id: String) { window.setDraft(text, for: id) }
    func quote(for id: String) -> ChatQuoteDraft? { window.quote(for: id) }
    func setQuote(_ quote: ChatQuoteDraft?, for id: String) { window.setQuote(quote, for: id) }

    func activeTurns(in id: String) -> [ChatProcessTurn] { turns[id] ?? [] }
    func acknowledgedMessages(in id: String) -> Set<UUID> { acknowledged[id] ?? [] }

    func sendText(in id: String, messageID: UUID, at date: Date, waitsForAnimation: Bool) {
        guard window.send(in: id, at: date, messageID: messageID) != nil else { return }
        refreshPreview(for: id)
        replyGates[id, default: ChatReplyGate()].send(messageID, waitsForAnimation: waitsForAnimation)
        let generation = replyGates[id]?.generation
        quietTasks.removeValue(forKey: id)?.cancel()
        quietTasks[id] = Task { [weak self] in
            do { try await Task.sleep(for: .seconds(2)) } catch { return }
            guard let self, let generation, replyGates[id]?.generation == generation else { return }
            quietTasks[id] = nil
            replyGates[id]?.quietWindowElapsed(generation: generation)
            startReplyIfReady(in: id)
        }

        scheduleAcknowledgement(messageID, in: id)
    }

    private func scheduleAcknowledgement(_ messageID: UUID, in id: String, delay: Duration = .milliseconds(1130)) {
        acknowledgementTasks[messageID] = Task { [weak self] in
            do { try await Task.sleep(for: delay) } catch { return }
            self?.acknowledgementTasks[messageID] = nil
            self?.acknowledged[id, default: []].insert(messageID)
        }
    }

    func sendAnimationFinished(_ messageID: UUID, in id: String) {
        replyGates[id]?.animationFinished(messageID)
        if replyGates[id]?.isAnimating != true, let reply = deferredReplies.removeValue(forKey: id) {
            deliverReply(reply, in: id)
        }
        startReplyIfReady(in: id)
    }

    private func startReplyIfReady(in id: String) {
        guard turns[id]?.isEmpty ?? true,
              let messageID = replyGates[id]?.takeReadyAnchor(),
              let message = window.messages(for: id).first(where: { $0.id == messageID })
        else { return }

        turns[id] = [ChatProcessTurn(id: messageID)]
        let toolArrivesAfterReply = id == "plants"
        replyTasks[messageID] = Task { [weak self] in
            let thought = ChatProcessStep(kind: .thought, title: "整理回复", detail: "从当前会话中整理一条简短回复。", running: false)
            let tool = Self.demoToolResult
            do {
                try await Task.sleep(for: .milliseconds(420))
                self?.updateTurn(messageID, in: id, steps: [.init(kind: .thought, title: thought.title, detail: thought.detail, running: true)])
                try await Task.sleep(for: .milliseconds(710))
                let runningTool = ChatProcessStep(kind: .tool, title: tool.title, detail: "正在读取本地样例。",
                                                  running: true, parameterSummary: tool.parameterSummary)
                self?.updateTurn(messageID, in: id, steps: toolArrivesAfterReply ? [thought] : [thought, runningTool])
                try await Task.sleep(for: .milliseconds(390))
                let stepsAtDelivery = toolArrivesAfterReply ? [thought] : [thought, tool]
                self?.updateTurn(messageID, in: id, steps: stepsAtDelivery)
                try await Task.sleep(for: .milliseconds(320))
                let reply = ChatLargeEmojiPresentation.classify(message.text) == nil ? "收到，我们继续聊吧。" : "😊"
                self?.replyTasks[messageID] = nil
                self?.deliverReply(ChatMessagePreview(id: UUID(), conversationID: id, role: .assistant,
                                                     text: reply, sentAt: .now, responseID: messageID,
                                                     processSteps: stepsAtDelivery), in: id)
            } catch { return }
        }
    }

    private static var demoToolResult: ChatProcessStep {
        ChatProcessStep(kind: .tool, title: "本地演示查询", detail: "已读取本地演示条目。", running: false,
                        parameterSummary: "示例条目")
    }

    private func deliverReply(_ reply: ChatMessagePreview, in id: String) {
        guard let messageID = reply.responseID else { return }
        guard replyGates[id]?.isAnimating != true else {
            deferredReplies[id] = reply
            return
        }
        turns[id]?.removeAll { $0.id == messageID }
        window.append(ChatMessagePreview(id: reply.id, conversationID: id, role: .assistant,
                                         text: reply.text, sentAt: .now, responseID: messageID,
                                         processSteps: reply.processSteps))
        refreshPreview(for: id)
        replyTasks[messageID] = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(410)) } catch { return }
            let thought = ChatProcessStep(kind: .thought, title: "整理回复", detail: "已整理本轮回复。演示工具状态已同步。", running: false)
            self?.window.updateProcess([thought, Self.demoToolResult], responseID: messageID, in: id)
            self?.replyTasks[messageID] = nil
        }
        startReplyIfReady(in: id)
    }

    private func cancelReply(anchoredTo message: ChatMessagePreview) {
        let id = message.conversationID
        acknowledgementTasks.removeValue(forKey: message.id)?.cancel()
        replyTasks.removeValue(forKey: message.id)?.cancel()
        replyGates[id]?.remove(message.id)
        turns[id]?.removeAll { $0.id == message.id }
        if deferredReplies[id]?.responseID == message.id { deferredReplies[id] = nil }
        sendAnimationFinished(message.id, in: id)
    }

    private func updateTurn(_ messageID: UUID, in id: String, steps: [ChatProcessStep]) {
        guard let index = turns[id]?.firstIndex(where: { $0.id == messageID }) else { return }
        turns[id]?[index].steps = steps
    }

    func sendPhotos(_ photos: [ChatPhotoAttachment], in id: String, messageID: UUID) {
        guard !photos.isEmpty else { return }
        window.sendPhotos(photos, in: id, messageID: messageID)
        refreshPreview(for: id)
        scheduleAcknowledgement(messageID, in: id)
    }

    func sendSticker(_ sticker: ChatStickerMessage, in id: String, messageID: UUID) {
        window.sendSticker(sticker, in: id, messageID: messageID)
        refreshPreview(for: id)
        // The local sticker ACK exercises the early-acknowledgement path.
        scheduleAcknowledgement(messageID, in: id, delay: .zero)
    }

    func delete(_ message: ChatMessagePreview) {
        window.removeMessage(message)
        cancelReply(anchoredTo: message)
        acknowledged[message.conversationID]?.remove(message.id)
        removeMedia(message)
        refreshPreview(for: message.conversationID)
    }

    func recall(_ message: ChatMessagePreview) {
        window.recall(message)
        cancelReply(anchoredTo: message)
        acknowledged[message.conversationID]?.remove(message.id)
        removeMedia(message)
        refreshPreview(for: message.conversationID)
    }

    private func removeMedia(_ message: ChatMessagePreview) {
        ChatPhotoFiles.remove(message.photos)
        if let sticker = message.sticker {
            try? FileManager.default.removeItem(at: sticker.imageURL.deletingLastPathComponent())
        }
    }

    private func refreshPreview(for id: String) {
        guard let latest = window.messages(for: id).last else {
            home.updatePreview(id, text: "新会话", timestamp: "")
            return
        }
        let preview: String
        if latest.isRecallNotice { preview = ChatMessageRecallInfo.noticeText }
        else if latest.isPhotoMessage { preview = "照片" }
        else if latest.isStickerMessage { preview = "贴纸" }
        else { preview = latest.text }
        home.updatePreview(id, text: preview, timestamp: latest.groupEndTimestamp)
    }

    func info(for id: String) -> ChatInfoData {
        let history = transcript(for: id)
        return ChatInfoData(
            selection: selection, models: Self.models,
            injection: .init(requestedAt: sampleMeasuredAt, retrieved: 3, included: 1),
            injectionRecords: [.init(id: 1, title: "示例偏好", detail: "本地样例 · 喜欢户外活动")],
            context: [
                .init(title: "指令 Prompt", count: 100), .init(title: "对话历史", count: 140),
                .init(title: "外部记忆", count: 120), .init(title: "工具结果", count: 0),
            ],
            contextMeasuredAt: sampleMeasuredAt, contextUnit: "Tokens",
            cache: refreshedCacheConversations.contains(id) ? .init(hit: 718, miss: 282) : .init(hit: 634, miss: 366),
            history: history, moments: .demo
        )
    }

    func refreshInfoCache(for id: String) async {
        guard !refreshedCacheConversations.contains(id) else { return }
        do {
            try await Task.sleep(for: .seconds(2))
            try Task.checkCancellation()
        } catch { return }
        guard home.conversations.contains(where: { $0.id == id }) else { return }
        refreshedCacheConversations.insert(id)
    }

    func selectModel(_ selection: ChatInfoData.ModelSelection) {
        guard Self.models.contains(selection.model), selection.model.qualityOptions.contains(selection.quality) else { return }
        self.selection = selection
    }
}
