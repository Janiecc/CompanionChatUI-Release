# CompanionChatUI

An iMessage-style SwiftUI chat interface for AI companions.

CompanionChatUI is a source release of the chat presentation layer used in Gavanie: conversation lists, grouped message bubbles, a multiline composer, rich message states, Chat Info, local media, appearance controls, and the motion hooks that tie the experience together.

It ships with a runnable local demo. No AI provider, backend, account, memory service, or production data is required.

<!-- Add the final device-recorded demo here before public release. -->

## Highlights

- **Chat List** — create, open, rename, delete, pin, mute, and mark conversations unread
- **Message presentation** — grouped bubbles, stable tail ownership, timestamps, quoted replies, recall and delete
- **Composer** — multiline input, Large Emoji for 1–3 standalone emoji, keyboard and panel coordination
- **Rich sending states** — composer-to-bubble flight, multiline landing, Large Emoji flight, outgoing photo/sticker entrance, sending → delivered → timestamp
- **Agent activity** — Thought Process, Tool Calling, loading, late tool updates, and reply handoff
- **Media** — photo picker, photo viewer, custom stickers, consecutive sticker sending, local media storage
- **Chat Info** — model presentation, conversation history, context/injection diagnostics, cache progress, Moments preview, wallpaper controls
- **Appearance** — neutral demo wallpapers, Liquid Glass options, light/dark wallpaper-aware presentation
- **Long transcripts** — lazy row materialization with stable message identity
- **Accessibility** — Reduce Motion-compatible fallbacks for motion-heavy paths

## Demo

The demo follows:

```text
Chat List → Chat Window → Chat Info
```

Everything is driven by local, deterministic sample data.

A seeded conversation demonstrates grouped messages, photos, Large Emoji, outgoing delivery states, Thought/Tool rows, and delayed replies. Chat Info includes synthetic diagnostics and a local Moments preview so the UI can be explored without connecting any production service.

Photos and stickers selected in the demo remain on-device.

## Motion architecture

The SwiftUI hierarchy, display models, demo data source, and adapter layer are open source.

Advanced animation choreography is provided by **GavanieMotion**, a separately distributed proprietary XCFramework. The public adapter exposes semantic operations such as preparing a send, presenting outgoing media, coordinating transcript layout, and revealing delivery state; the geometry, timing curves, shader work, and motion choreography remain inside the binary.

```text
Local demo data
      ↓
SwiftUI presentation
      ↓
ChatMotion adapter
      ↓
GavanieMotion.xcframework
```

The default build uses the pinned GavanieMotion binary from the repository release.

A compatibility mode is also available and builds without the proprietary binary, using the public fallback presentation paths instead.

## Requirements

- iOS 26.0 or later
- macOS 26.0 or later for Swift package tests
- Xcode with a Swift 6.2 or later toolchain

The current GavanieMotion release contains arm64 slices for iPhoneOS and the iOS Simulator SDK.

## Run the demo

Open:

```text
Demo/ChatDemo.xcodeproj
```

Select the **ChatDemo** scheme and run it on an iPhone or compatible simulator.

For a generic device build with code signing disabled:

```sh
xcodebuild \
  -project Demo/ChatDemo.xcodeproj \
  -scheme ChatDemo \
  -configuration Debug \
  -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

SwiftPM resolves the pinned GavanieMotion release automatically through `Package.swift`.

### Local binary override

For local framework development, place a compatible binary at:

```text
Vendor/GavanieMotion.xcframework
```

The package will prefer that local copy over the remote release.

### Compatibility mode

To build without GavanieMotion:

```sh
mkdir -p Vendor
touch Vendor/.fallback
```

Resolve/build the package again. Remove `Vendor/.fallback` to return to the full-motion configuration.

## Tests

Run the platform-independent presentation/state tests with:

```sh
swift test
```

The demo project also contains UI tests for the main Chat List → Chat Window → Chat Info flow.

## What this repository is — and is not

CompanionChatUI is a **presentation-layer reference and runnable demo**, not a complete AI companion backend or turnkey chat SDK.

Included:

- SwiftUI chat presentation
- local conversation state and deterministic fixtures
- media presentation
- Chat Info presentation
- public motion adapter
- fallback behavior and tests

Not included:

- AI provider integration
- production Gateway / Owner BFF
- Memory Vault or long-term memory runtime
- MCP / Codex runtime integration
- authentication or credential lifecycle
- production diagnostics transport/storage
- real conversations, prompts, memories, identities, or service origins

See [OPEN_SOURCE_SCOPE.md](OPEN_SOURCE_SCOPE.md) for the frozen extraction boundary.

## Project structure

```text
Demo/
  ChatDemo/             Runnable SwiftUI demo
  ChatDemoUITests/      Main interaction-flow tests

Sources/
  ChatMotion/           Public motion adapter and fallback layer

Tests/
  ChatCoreTests/        Presentation/state tests

Package.swift           SwiftPM + GavanieMotion binary target
OPEN_SOURCE_SCOPE.md    Public/private extraction boundary
NOTICE.md               Asset and source notes
```

## Privacy

The demo does not contact Gavanie production services.

Sample conversations, diagnostics, Moments content, and media fixtures are synthetic/local. User-selected photos and stickers are processed and stored locally by the demo.

## Licensing

The CompanionChatUI source and original demo artwork are available under the [MIT License](LICENSE).

`GavanieMotion.xcframework` is **not** covered by the MIT license. It is proprietary and distributed under the separate [GavanieMotion binary license](GAVANIE_MOTION_LICENSE.md), which permits use of the distributed binary with CompanionChatUI.

Asset and source provenance notes are documented in [NOTICE.md](NOTICE.md).
