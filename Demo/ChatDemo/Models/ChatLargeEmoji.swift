import CoreGraphics
import Foundation

/// Issue #229: iMessage-style standalone emoji presentation.
///
/// Classification is deliberately pure and grapheme-cluster based, so it can
/// run on the macOS verification host and never depends on a guessed UTF-16
/// length. Only 1–3 *emoji* grapheme clusters get the standalone presentation;
/// everything else keeps the existing bubble/text path.
struct ChatLargeEmojiPresentation: Equatable {
    enum Tier: Int, Equatable, CaseIterable {
        case extraLarge = 1
        case large = 2
        case medium = 3

        /// Initial device-tuning values. The issue explicitly keeps the exact
        /// sizes open for physical-iPhone acceptance; the tiers only need to
        /// stay distinct and strictly decreasing (1 > 2 > 3).
        var pointSize: CGFloat {
            switch self {
            case .extraLarge: 96
            case .large: 64
            case .medium: 48
            }
        }
    }

    /// The trimmed display text (never the original whitespace around it).
    let text: String
    let count: Int
    let tier: Tier

    var pointSize: CGFloat { tier.pointSize }

    /// Returns nil for 4+ emoji, mixed text, and any content that must keep
    /// the normal message presentation.
    static func classify(_ text: String) -> ChatLargeEmojiPresentation? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        var count = 0
        for character in trimmed {
            guard isEmojiGrapheme(character) else { return nil }
            count += 1
            guard count <= 3 else { return nil }
        }
        guard let tier = Tier(rawValue: count) else { return nil }
        return ChatLargeEmojiPresentation(text: trimmed, count: count, tier: tier)
    }

    /// A single User-Perceived Character is one emoji when it is either:
    /// - a code point with Emoji_Presentation, or
    /// - a complete sequence carrying an explicit emoji signal
    ///   (VS16 / ZWJ / skin-tone modifier / keycap / regional-indicator pair).
    ///
    /// Plain digits, `#`, `*`, `©` and other emoji-capable-but-text-default
    /// symbols therefore never become false positives.
    private static func isEmojiGrapheme(_ character: Character) -> Bool {
        let scalars = Array(character.unicodeScalars)
        guard let first = scalars.first else { return false }

        let hasEmojiPresentation = scalars.contains { $0.properties.isEmojiPresentation }
        let hasVariationSelector16 = scalars.contains { $0.value == 0xFE0F }
        let hasZeroWidthJoiner = scalars.contains { $0.value == 0x200D }
        let hasKeycap = scalars.contains { $0.value == 0x20E3 }
        let hasEmojiModifier = scalars.contains {
            (0x1F3FB...0x1F3FF).contains($0.value)
        }
        let isRegionalIndicatorPair = scalars.count == 2 && scalars.allSatisfy {
            (0x1F1E6...0x1F1FF).contains($0.value)
        }

        if isRegionalIndicatorPair { return true }
        if hasKeycap { return true }
        if hasEmojiPresentation { return true }

        // Sequences whose base may use the text-default form. Require the base
        // itself to be emoji-capable so digits/ordinary symbols stay excluded.
        let baseIsEmojiCapable = first.properties.isEmoji
        let baseIsPlainASCII = first.isASCII && !hasKeycap
        if hasVariationSelector16, baseIsEmojiCapable, !baseIsPlainASCII {
            return true
        }
        if hasZeroWidthJoiner, baseIsEmojiCapable {
            return true
        }
        if hasEmojiModifier, baseIsEmojiCapable {
            return true
        }
        return false
    }
}

/// Shared eligibility for the composer and settled transcript.
enum ChatLargeEmojiPresentationPolicy {
    static func presentation(for message: ChatMessagePreview,
                             isSelecting: Bool = false) -> ChatLargeEmojiPresentation? {
        guard !isSelecting, message.quote == nil,
              !message.isPhotoMessage, !message.isStickerMessage, !message.isRecallNotice else {
            return nil
        }
        return ChatLargeEmojiPresentation.classify(message.text)
    }
}
