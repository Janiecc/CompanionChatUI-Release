// CompanionChatUI © 2026 Janiecc.
// Source-available under LICENSE. Provenance marker: CCUI-JANIECC-2026-A17.

import SwiftUI

public enum ChatMotionEvent: Equatable {
    case message
    case panel
    case info
    case menu
}

@MainActor
public protocol ChatMotionProviding {
    func animation(for event: ChatMotionEvent, reduceMotion: Bool) -> Animation?
    func transition(for event: ChatMotionEvent, reduceMotion: Bool) -> AnyTransition
}

public struct DefaultChatMotionProvider: ChatMotionProviding {
    public init() {}

    public func animation(for event: ChatMotionEvent, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeOut(duration: 0.18)
    }

    public func transition(for event: ChatMotionEvent, reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .identity : .opacity
    }
}
