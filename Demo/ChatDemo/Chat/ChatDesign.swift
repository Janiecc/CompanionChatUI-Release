import SwiftUI

enum ChatMetrics {
    /// Spacing scale: 2 / 4 / 6 / 8 / 10 / 12 / 16 / 20 / 24 / 32 pt.
    /// Everyday composition prefers 8 / 12 / 16.
    enum Spacing {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 20
        static let xxl: CGFloat = 24
        static let xxxl: CGFloat = 32
    }

    /// Corner radius tokens. `capsule` intent is expressed with
    /// `Capsule()` / `.clipShape(.capsule)`, not a numeric 999.
    enum Radius {
        static let small: CGFloat = 10
        static let card: CGFloat = 18
        static let large: CGFloat = 30
    }
}

extension Color {
    static let chatUnreadAccent = Color(red: 0xD5 / 255, green: 0x66 / 255, blue: 0x7A / 255)
    static let chatInfoAccent = Color(red: 0x38 / 255, green: 0x7F / 255, blue: 0xBE / 255)
    static let chatAccentLightBlue = Color(red: 0x83 / 255, green: 0xBC / 255, blue: 0xEF / 255)
}

enum ChatFontWeight {
    case regular, medium, semibold
}

extension Font {
    /// PingFang SC — default UI font for text content (spec §7.1).
    static func chatPingFang(
        _ size: CGFloat,
        weight: ChatFontWeight = .regular,
        relativeTo style: Font.TextStyle = .body
    ) -> Font {
        switch weight {
        case .regular: .custom("PingFangSC-Regular", size: size, relativeTo: style)
        case .medium: .custom("PingFangSC-Medium", size: size, relativeTo: style)
        case .semibold: .custom("PingFangSC-Semibold", size: size, relativeTo: style)
        }
    }

}
