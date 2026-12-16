import Foundation

nonisolated enum ChatWallpaperScene: String, CaseIterable, Codable, Sendable {
    case lightBlue, deepBlue

    var assetName: String {
        switch self {
        case .lightBlue: "ChatWallpaperLight"
        case .deepBlue: "ChatWallpaperDeep"
        }
    }

    static let mockDefault = Self.lightBlue
}

struct ChatQuoteInfo: Equatable {
    let messageID: UUID
    let snapshot: String
    let authorName: String
    let isAssistant: Bool
}

/// The pending quote shown in the composer before sending. Stored per
/// conversation next to the draft; never mixed into the draft text.
struct ChatQuoteDraft: Equatable {
    let messageID: UUID
    let text: String
    let authorName: String
    let isAssistant: Bool
}

/// Render-time state of a quoted message reference. 撤回/删除 must update the
/// quoting bubbles' state correctly instead of leaking the original snapshot.
enum ChatQuoteResolution: Equatable {
    case active(String)
    case recalled
    case deleted
}

struct ChatMessagePreview: Identifiable, Equatable {
    enum Role: Equatable { case user, assistant }
    enum IncomingLayout: Equatable { case standard, continuation, toolReply }

    let id: UUID
    let conversationID: ChatConversationPreview.ID
    let role: Role
    var text: String
    /// Real send time; drives the 10-second time-group rule. The display
    /// string below is presentation only and is never used for grouping.
    let sentAt: Date
    var timestampDisplay: String? = nil
    var separatorDisplay: String? = nil
    var incomingLayout: IncomingLayout = .standard
    var responseID: UUID? = nil
    var processSteps: [ChatProcessStep] = []
    /// 引用回复 metadata. Nil for normal messages. The body stays plain.
    var quote: ChatQuoteInfo? = nil
    /// 撤回记录. A non-nil value turns this row into the centered system
    /// notice — no avatar, no bubble, no separate timestamp.
    var recall: ChatMessageRecallInfo? = nil

    var photos: [ChatPhotoAttachment] = []
    var isPhotoMessage: Bool { !photos.isEmpty }

    /// A sent custom sticker. Its image is a message-owned copy, so a later
    /// library deletion never affects the transcript.
    var sticker: ChatStickerMessage? = nil
    var isStickerMessage: Bool { sticker != nil }

    var isRecallNotice: Bool { recall != nil }

    /// Figma-style HH:mm display text, derived from the real send time.
    static func timestampString(from date: Date) -> String {
        date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }

    /// Derive the visible transcript from ordered semantic times. Recalled
    /// messages retain their original send day and can carry its separator.
    static func transcriptPresentation(_ messages: [Self], calendar: Calendar) -> [Self] {
        var dateStyle = Date.FormatStyle.dateTime.year().month().day().locale(Locale(identifier: "zh_CN"))
        dateStyle.calendar = calendar
        dateStyle.timeZone = calendar.timeZone
        var previousDate: Date?
        return messages.map { row in
            var message = row
            message.timestampDisplay = nil // The existing clock formats sentAt at the group end.
            if let previousDate, !calendar.isDate(previousDate, inSameDayAs: row.sentAt) {
                message.separatorDisplay = row.sentAt.formatted(dateStyle)
            } else {
                message.separatorDisplay = nil
            }
            previousDate = row.sentAt
            return message
        }
    }

    /// A visual group shows a timestamp on its last row. Same-sender messages within
    /// 10 seconds share a group. Consecutive bubbles of one response share
    /// a group even if a later bubble would otherwise split on that gap.
    static func startsNewGroup(_ message: Self, after previous: Self, calendar: Calendar? = nil) -> Bool {
        if let calendar, message.separatorDisplay != nil || !calendar.isDate(message.sentAt, inSameDayAs: previous.sentAt) {
            return true
        }
        if message.role == previous.role,
           let responseID = message.responseID, responseID == previous.responseID {
            return false
        }
        return message.role != previous.role
            || message.separatorDisplay != nil
            || message.sentAt.timeIntervalSince(previous.sentAt) > 10
    }

    /// The group-end clock. Prefer the stored display string; fall back to
    /// the message's real send time so a continuation with no stored label
    /// still shows the last bubble's time.
    var groupEndTimestamp: String {
        timestampDisplay ?? Self.timestampString(from: sentAt)
    }

    static func startsGroup(at index: Int, in messages: [Self], calendar: Calendar? = nil) -> Bool {
        guard messages.indices.contains(index) else { return false }
        return index == 0 || startsNewGroup(messages[index], after: messages[index - 1], calendar: calendar)
    }

    static func endsGroup(at index: Int, in messages: [Self], calendar: Calendar? = nil) -> Bool {
        guard messages.indices.contains(index) else { return false }
        let next = index + 1
        guard messages.indices.contains(next) else { return true }
        return startsNewGroup(messages[next], after: messages[index], calendar: calendar)
    }
}
