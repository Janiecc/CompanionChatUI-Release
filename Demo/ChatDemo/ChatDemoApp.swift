import ChatMotion
import SwiftUI

@main
struct ChatDemoApp: App {
    @State private var source = DemoChatDataSource()

    var body: some Scene {
        WindowGroup {
            ChatView(source: source, motion: GavanieMotionProvider())
        }
    }
}
