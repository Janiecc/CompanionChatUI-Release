import Foundation

/// Message-owned sticker copy. Sent stickers keep their own image file so a
/// later library deletion never breaks a message already in the transcript.
struct ChatStickerMessage: Identifiable, Equatable, Sendable {
    let id: UUID
    let imageURL: URL
    let pixelWidth: Int
    let pixelHeight: Int
}
