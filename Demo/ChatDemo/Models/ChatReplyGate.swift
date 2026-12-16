import Foundation

/// One mock reply round becomes eligible after outbound motion and the quiet window.
struct ChatReplyGate {
    private var pendingIDs: [UUID] = []
    private var unfinishedAnimations: Set<UUID> = []
    private var isQuiet = false
    private(set) var generation = 0

    var isAnimating: Bool { !unfinishedAnimations.isEmpty }

    mutating func send(_ id: UUID, waitsForAnimation: Bool) {
        pendingIDs.append(id)
        if waitsForAnimation { unfinishedAnimations.insert(id) }
        generation += 1
        isQuiet = false
    }

    mutating func animationFinished(_ id: UUID) {
        unfinishedAnimations.remove(id)
    }

    mutating func quietWindowElapsed(generation: Int) {
        if generation == self.generation { isQuiet = true }
    }

    mutating func remove(_ id: UUID) {
        pendingIDs.removeAll { $0 == id }
        unfinishedAnimations.remove(id)
    }

    mutating func takeReadyAnchor() -> UUID? {
        guard isQuiet, !isAnimating, let anchor = pendingIDs.last else { return nil }
        pendingIDs.removeAll()
        isQuiet = false
        return anchor
    }
}
