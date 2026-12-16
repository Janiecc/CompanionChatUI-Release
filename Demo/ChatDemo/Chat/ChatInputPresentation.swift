import CoreGraphics

enum ChatWindowInputState {
    enum Surface: Equatable {
        case idle, keyboard, attachments, stickers, photos

        var isPanel: Bool { self == .attachments || self == .stickers || self == .photos }
    }
}

enum ChatAttachmentAction: String, CaseIterable, Identifiable {
    case photo = "照片", camera = "相机", file = "文件"
    case location = "位置", music = "音乐", gift = "礼物"

    var id: String { rawValue }
    var symbol: String {
        switch self {
        case .photo: "photo"
        case .camera: "camera"
        case .file: "folder"
        case .location: "mappin"
        case .music: "music.note"
        case .gift: "gift"
        }
    }
    var unavailableMessage: String {
        switch self {
        case .photo: "照片发送暂未接入，当前不会选取或上传照片。"
        case .camera: "相机发送暂未接入，当前不会启用摄像头。"
        case .file: "文件发送暂未接入，当前不会读取或上传文件。"
        case .location: "位置分享暂未接入，当前不会获取定位。"
        case .music: "音乐分享暂未接入。"
        case .gift: "礼物功能暂未接入。"
        }
    }
}

struct ChatPhotoPanelGeometry {
    /// Preferred height of the inline photo sheet (the "quick grid" half-screen).
    static let preferredHalfHeight: CGFloat = 360
    static let topClearance: CGFloat = 12

    /// The sheet pushes the Composer up, but never off the top of the viewport.
    static func halfHeight(safeHeight: CGFloat, composerHeight: CGFloat) -> CGFloat {
        min(preferredHalfHeight, max(0, safeHeight - composerHeight - topClearance))
    }
}
