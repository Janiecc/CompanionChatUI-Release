import Foundation

struct ChatProcessStep: Equatable, Identifiable {
    enum Kind: String, Equatable { case thought, tool }

    let kind: Kind
    let title: String
    let detail: String
    let running: Bool
    var parameterSummary: String? = nil

    var id: Kind { kind }
}

struct ChatProcessTurn: Equatable, Identifiable {
    /// The message that started the turn anchors its temporary transcript row.
    let id: UUID
    var steps: [ChatProcessStep] = []
}

struct ChatProcessRequest: Identifiable {
    let turnID: UUID
    let kind: ChatProcessStep.Kind

    var id: String { "\(turnID.uuidString).\(kind.rawValue)" }
}
