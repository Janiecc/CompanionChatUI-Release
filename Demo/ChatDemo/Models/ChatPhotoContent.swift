import Foundation

/// Local references only. Image data never enters drafts, batch text or a network request.
nonisolated struct ChatPhotoAttachment: Identifiable, Equatable, Sendable {
    enum Source: Equatable, Sendable {
        case local(original: URL, thumbnail: URL)
        case synthetic(Int)
    }
    let id: UUID
    let source: Source
    let pixelWidth: Int
    let pixelHeight: Int

    static func synthetic(_ index: Int) -> Self {
        Self(id: UUID(), source: .synthetic(index),
             pixelWidth: index.isMultiple(of: 2) ? 1200 : 800,
             pixelHeight: index.isMultiple(of: 2) ? 800 : 1200)
    }
}

/// UI cursor only: attachments and their identity/order are never mutated by a swipe.
struct ChatPhotoImportGate {
    private(set) var token: UUID?
    mutating func begin(selectionCount: Int) -> UUID? {
        guard token == nil, selectionCount > 0 else { return nil }
        let next = UUID()
        token = next
        return next
    }
    mutating func finish(_ expected: UUID) -> Bool {
        guard token == expected else { return false }
        token = nil
        return true
    }
    mutating func cancel() { token = nil }
}
