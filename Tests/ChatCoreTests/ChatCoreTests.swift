import Foundation
import Testing
@testable import ChatCore

struct ChatCoreTests {
    @Test func rejectsBlankDraftAndKeepsOtherConversationDraft() {
        var state = ChatWindowState()
        state.setDraft("  ", for: "first")
        state.setDraft("Hello", for: "second")
        let blank = state.send(in: "first")
        #expect(blank == nil)
        #expect(state.draft(for: "second") == "Hello")
        let sent = state.send(in: "second")
        #expect(sent?.text == "Hello")
        #expect(state.draft(for: "second").isEmpty)
        #expect(state.messages(for: "first").isEmpty)
    }

    @Test func consecutiveMediaSendsPreserveMessageIdentityOrderAndDraft() {
        var state = ChatWindowState()
        let conversation = "demo"
        state.setDraft("Keep this draft", for: conversation)
        let stickerIDs = (0..<3).map { _ in UUID() }
        let photoMessageID = UUID()
        let photo = ChatPhotoAttachment.synthetic(1)
        let stickers = stickerIDs.map { id in
            ChatStickerMessage(id: UUID(), imageURL: FileManager.default.temporaryDirectory
                .appendingPathComponent(id.uuidString), pixelWidth: 60, pixelHeight: 60)
        }

        for (id, sticker) in zip(stickerIDs, stickers) {
            state.sendSticker(sticker, in: conversation, messageID: id)
        }
        state.sendPhotos([photo], in: conversation, messageID: photoMessageID)
        state.sendPhotos([], in: conversation, messageID: UUID())

        let messages = state.messages(for: conversation)
        #expect(messages.map(\.id) == stickerIDs + [photoMessageID])
        #expect(messages.compactMap(\.sticker) == stickers)
        #expect(messages.last?.photos == [photo])
        #expect(state.draft(for: conversation) == "Keep this draft")
    }

    @Test func localListActionsUseStableIdentity() {
        var list = ChatHomeState(conversations: [])
        let first = list.createConversation()
        let second = list.createConversation()
        list.rename(first, to: "Walk")
        list.toggleUnread(first)
        list.toggleMute(first)
        list.togglePinned(first)
        let opened = list.open(first)
        #expect(opened)
        #expect(list.conversations.first { $0.id == first }?.title == "Walk")
        #expect(list.conversations.first { $0.id == first }?.hasUnread == false)
        #expect(list.conversations.first { $0.id == first }?.isPinned == true)
        list.delete(second)
        let openedDeleted = list.open(second)
        #expect(!openedDeleted)
    }

    @Test func onlyTheLastMessageOfEachGroupOwnsATail() {
        let base = Date(timeIntervalSince1970: 10)
        let messages = [
            ChatMessagePreview(id: UUID(), conversationID: "demo", role: .assistant, text: "Hello", sentAt: base),
            ChatMessagePreview(id: UUID(), conversationID: "demo", role: .assistant, text: "A second message",
                               sentAt: base.addingTimeInterval(2)),
            ChatMessagePreview(id: UUID(), conversationID: "demo", role: .user, text: "Hi",
                               sentAt: base.addingTimeInterval(3)),
        ]
        let tails = messages.enumerated().map { index, message in
            ChatBubbleTail.ownership(role: message.role, endsGroup: ChatMessagePreview.endsGroup(at: index, in: messages))
        }
        #expect(tails == [.none, .left, .right])
    }

    @Test func largeEmojiKeepsTheThreeAcceptedSizes() {
        #expect(ChatLargeEmojiPresentation.classify("🌿")?.pointSize == 96)
        #expect(ChatLargeEmojiPresentation.classify("🌿🌿")?.pointSize == 64)
        #expect(ChatLargeEmojiPresentation.classify("🌿🌿🌿")?.pointSize == 48)
        #expect(ChatLargeEmojiPresentation.classify("🌿🌿🌿🌿") == nil)
        #expect(ChatLargeEmojiPresentation.classify("hello 🌿") == nil)
    }

    @Test func quoteResolvesToRecallAndDeletion() throws {
        var state = ChatWindowState()
        state.setDraft("Hello", for: "demo")
        let sent = state.send(in: "demo")
        let message = try #require(sent)
        #expect(state.resolveQuotedMessage(message.id, snapshot: "Hello", in: "demo") == .active("Hello"))
        state.recall(message)
        #expect(state.resolveQuotedMessage(message.id, snapshot: "Hello", in: "demo") == .recalled)
        state.removeMessage(message)
        #expect(state.resolveQuotedMessage(message.id, snapshot: "Hello", in: "demo") == .deleted)
    }

    @Test func lateToolPreservesReplyIdentityAndGroupClock() throws {
        let date = Date(timeIntervalSince1970: 60)
        let response = UUID()
        let reply = ChatMessagePreview(id: UUID(), conversationID: "demo", role: .assistant, text: "Ready",
                                       sentAt: date, responseID: response)
        var state = ChatWindowState()
        state.append(reply)
        let thought = ChatProcessStep(kind: .thought, title: "Thought", detail: "Demo", running: false)
        let tool = ChatProcessStep(kind: .tool, title: "Tool", detail: "Local result", running: false)
        state.updateProcess([thought], responseID: response, in: "demo")
        state.updateProcess([thought, tool], responseID: response, in: "demo")

        let rows = state.messages(for: "demo")
        let updated = try #require(rows.first)
        #expect(rows.count == 1)
        #expect(updated.id == reply.id)
        #expect(updated.sentAt == date)
        #expect(updated.responseID == response)
        #expect(updated.processSteps == [thought, tool])
    }

    @Test func mockReplyWaitsForQuietAndSendAnimation() {
        let message = UUID()
        var gate = ChatReplyGate()
        gate.send(message, waitsForAnimation: true)

        let premature = gate.takeReadyAnchor()
        #expect(premature == nil)

        gate.quietWindowElapsed(generation: gate.generation)
        let whileFlying = gate.takeReadyAnchor()
        #expect(whileFlying == nil)

        gate.animationFinished(message)
        let ready = gate.takeReadyAnchor()
        let consumed = gate.takeReadyAnchor()
        #expect(ready == message)
        #expect(consumed == nil)
    }

    @Test func rapidSendResetsQuietWindowAndCoalescesReply() {
        let first = UUID(), latest = UUID()
        var gate = ChatReplyGate()
        gate.send(first, waitsForAnimation: true)
        let oldGeneration = gate.generation
        gate.send(latest, waitsForAnimation: true)
        gate.animationFinished(first)
        gate.animationFinished(latest)
        gate.quietWindowElapsed(generation: oldGeneration)

        let stale = gate.takeReadyAnchor()
        #expect(stale == nil)

        gate.quietWindowElapsed(generation: gate.generation)
        let ready = gate.takeReadyAnchor()
        #expect(ready == latest)
    }

    @Test func noMotionAndRecallingLatestPreserveRemainingReply() {
        let first = UUID(), recalled = UUID()
        var gate = ChatReplyGate()
        gate.send(first, waitsForAnimation: false)
        gate.send(recalled, waitsForAnimation: true)
        gate.remove(recalled)

        #expect(!gate.isAnimating)
        gate.quietWindowElapsed(generation: gate.generation)
        let ready = gate.takeReadyAnchor()
        #expect(ready == first)
    }
}
