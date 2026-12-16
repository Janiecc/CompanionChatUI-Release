import CoreGraphics

enum ChatInfoTab: String, CaseIterable, Identifiable {
    case information = "信息"
    case wallpaper = "背景"
    case moments = "朋友圈"

    var id: Self { self }

    var accessibilityID: String {
        switch self {
        case .information: "chat.info.tab.information"
        case .wallpaper: "chat.info.tab.wallpaper"
        case .moments: "chat.info.tab.moments"
        }
    }
}

struct ChatInfoPresentation {
    enum Menu: Hashable { case more, model, modelList }

    private(set) var tab: ChatInfoTab = .information
    var menu: Menu?
    private(set) var isEditingWallpapers = false
    private(set) var wallpapersToDelete: Set<ChatWallpaperID> = []

    mutating func toggleWallpaperEditing() {
        if isEditingWallpapers { finishEditingWallpapers() }
        else { isEditingWallpapers = true }
    }

    mutating func toggleRemoval(of wallpaper: ChatWallpaperID) {
        guard isEditingWallpapers, wallpaper.importID != nil else { return }
        if wallpapersToDelete.remove(wallpaper) == nil { wallpapersToDelete.insert(wallpaper) }
    }

    mutating func finishEditingWallpapers() {
        isEditingWallpapers = false
        wallpapersToDelete.removeAll()
    }

    mutating func select(_ tab: ChatInfoTab) {
        self.tab = tab
        menu = nil
        finishEditingWallpapers()
    }
}

enum ChatInfoLayout {
    static let avatarSize: CGFloat = 82
    static let avatarTopInset: CGFloat = 39
}
