// swift-tools-version: 6.2
import Foundation
import PackageDescription

let binaryPath = "Vendor/GavanieMotion.xcframework"
let packageDirectory = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let usesCompatibilityMode = FileManager.default.fileExists(
    atPath: packageDirectory.appendingPathComponent("Vendor/.fallback").path
)
let hasLocalBinary = FileManager.default.fileExists(
    atPath: packageDirectory.appendingPathComponent(binaryPath).appendingPathComponent("Info.plist").path
)

let motionTarget: Target?
if usesCompatibilityMode {
    motionTarget = nil
} else if hasLocalBinary {
    motionTarget = .binaryTarget(name: "GavanieMotion", path: binaryPath)
} else {
    motionTarget = .binaryTarget(
        name: "GavanieMotion",
        url: "https://github.com/Janiecc/CompanionChatUI-Release/releases/download/motion-v0.1.0-rc.3/GavanieMotion.xcframework.zip",
        checksum: "50eba0afae1f227f6033dd052d96894a30b0c00c582aaba8f3348566aeb7f32c"
    )
}

var targets: [Target] = [
    .target(
        name: "ChatMotion",
        dependencies: motionTarget == nil ? [] : [.target(name: "GavanieMotion", condition: .when(platforms: [.iOS]))]
    ),
    .target(name: "ChatCore", path: "Demo/ChatDemo/Models"),
    .testTarget(name: "ChatCoreTests", dependencies: ["ChatCore"]),
]
if let motionTarget {
    targets.append(motionTarget)
}

let package = Package(
    name: "CompanionChatUI",
    platforms: [.iOS(.v26), .macOS(.v26)],
    products: [.library(name: "ChatMotion", targets: ["ChatMotion"])],
    targets: targets,
    swiftLanguageModes: [.v5]
)
