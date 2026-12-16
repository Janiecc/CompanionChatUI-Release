import Foundation

struct ChatParticipantPreview: Equatable {
    let name: String
    let avatarSymbol: String
    let avatarOwner: ChatAvatarOwner
    var avatarFileURL: URL? = nil

    static let assistant = Self(name: "Companion", avatarSymbol: "sparkles", avatarOwner: .assistant)
    static let user = Self(name: "You", avatarSymbol: "person.fill", avatarOwner: .viewer)
}
