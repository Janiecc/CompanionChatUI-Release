# CompanionChatUI

一个面向 AI 陪伴场景的 iMessage 风格 SwiftUI 聊天界面。

CompanionChatUI 来自 Gavanie 正式产品中正在使用的 Chat 呈现层。我把其中相对独立的聊天 UI 抽离成了一个可以单独运行的项目：包括会话列表、消息气泡、多行输入框、发送状态、Thought Process / Tool Calling、照片与表情包、Chat Info、壁纸与 Liquid Glass，以及整套动效的公开接入层。

它自带本地 Demo，不需要 API Key，不需要后端，也不会连接 Gavanie 的生产环境。clone 下来就可以直接看界面和交互。

**[English version ↓](#english)**

<!-- 在正式公开前，把真机录制的 Gavanie / CompanionChatUI Demo 放在这里。 -->

## 主要内容

- **Chat List**：新建、打开、重命名、删除、置顶、静音、未读状态
- **消息呈现**：连续消息分组、气泡尾巴、时间戳、引用回复、撤回与删除
- **Composer**：多行输入、1–3 个独立 Emoji 的 Large Emoji 呈现、键盘与附件面板协调
- **发送过程**：输入框 → 气泡飞行、多行消息落位、Large Emoji 飞行、照片 / 表情包发送入场、发送中 → 已送达 → 时间戳
- **Agent 状态**：Thought Process、Tool Calling、loading、晚到 Tool 更新与正式回复 handoff
- **媒体消息**：系统照片选择器、照片查看器、自定义表情包、连续发送表情包、本地媒体存储
- **Chat Info**：模型信息、聊天记录、Context / Injection / Cache 展示、Moments 预览、壁纸设置
- **外观**：本地壁纸、Liquid Glass、根据壁纸明暗调整的文字与控件呈现
- **长聊天性能**：LazyVStack 虚拟化，同时保持稳定的消息 identity
- **辅助功能**：Reduce Motion 下提供对应的兼容路径

## Demo

Demo 的主要浏览路径是：

```text
Chat List → Chat Window → Chat Info
```

所有内容都来自本地、可重复的 Mock 数据。

默认会话已经准备了普通消息、照片、Large Emoji、发送状态和回复流程。你也可以自己发送消息，观察 Thought / Tool / loading / reply 的完整呈现；Chat Info 中则使用合成数据展示 Context、Injection、Cache 和 Moments 等界面。

在 Demo 中选择的照片和表情包只会在本机处理。

## 动效是怎么处理的？

CompanionChatUI 的 SwiftUI 界面、展示模型、本地数据源和 adapter 都是开源的。

但我没有把 Gavanie 的核心动画实现一起开放源码。

完整动效由单独发布的 **GavanieMotion.xcframework** 提供，包括发送路径、几何计算、时间曲线、复杂 handoff、撤回 Shader、键盘 / transcript 协调等实现。公开仓只保留语义化的调用接口，因此可以完整体验这些动画，又不会把具体实现塞进 UI 代码里。

```text
本地 Demo 数据
      ↓
SwiftUI UI / 状态
      ↓
ChatMotion adapter
      ↓
GavanieMotion.xcframework
```

默认配置会通过 SwiftPM 自动获取仓库 Release 中固定版本的 GavanieMotion binary。

如果你只想运行公开源码，也可以启用 compatibility mode；此时不会加载 proprietary binary，而是使用系统效果和公开 fallback。

## 环境要求

- iOS 26.0+
- macOS 26.0+（运行 Swift package tests）
- 支持 Swift 6.2+ toolchain 的 Xcode

当前 GavanieMotion binary 包含：

- iPhoneOS arm64
- iOS Simulator SDK arm64

## 运行 Demo

打开：

```text
Demo/ChatDemo.xcodeproj
```

选择 **ChatDemo** scheme，然后运行在 iPhone 或兼容的模拟器上即可。

如果只需要做 generic iPhoneOS build：

```sh
xcodebuild \
  -project Demo/ChatDemo.xcodeproj \
  -scheme ChatDemo \
  -configuration Debug \
  -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO \
  build
```

`Package.swift` 会默认解析已经固定版本和 checksum 的 GavanieMotion release。

### 使用本地 GavanieMotion

如果你正在本地调试 framework，可以把兼容版本放到：

```text
Vendor/GavanieMotion.xcframework
```

Package 会优先使用本地 binary，而不是远程 Release。

### Compatibility Mode

如果不想加载 GavanieMotion：

```sh
mkdir -p Vendor
touch Vendor/.fallback
```

重新 resolve / build 即可。

删除 `Vendor/.fallback` 后会恢复完整动效版本。

## 测试

运行公开的 presentation / state tests：

```sh
swift test
```

Demo 工程中还包含覆盖 Chat List → Chat Window → Chat Info 主流程的 UI Tests。

## 这个仓库是什么，又不是什么

CompanionChatUI 是一个**可以直接运行的聊天呈现层参考实现**，不是完整 AI 陪伴产品，也不是把 Gavanie 整套后端一起打包出来的聊天 SDK。

这里包含：

- SwiftUI Chat UI
- 本地 conversation state 与 deterministic fixtures
- 照片 / 表情包呈现
- Chat Info
- public motion adapter
- compatibility fallback
- presentation / state tests

这里不包含：

- AI provider 接入
- Gavanie production Gateway / Owner BFF
- Memory Vault 或长期记忆运行时
- MCP / Codex runtime
- 登录、认证与 credential 生命周期
- production diagnostics 的传输与持久化
- 真实聊天、Prompt、Memory、身份信息或生产服务地址

更完整的公开 / 私有边界见 [OPEN_SOURCE_SCOPE.md](OPEN_SOURCE_SCOPE.md)。

## 项目结构

```text
Demo/
  ChatDemo/             可直接运行的 SwiftUI Demo
  ChatDemoUITests/      主要交互流程测试

Sources/
  ChatMotion/           公开 motion adapter 与 fallback

Tests/
  ChatCoreTests/        presentation / state tests

Package.swift           SwiftPM + GavanieMotion binary target
OPEN_SOURCE_SCOPE.md    开源边界说明
NOTICE.md               资源与源码来源说明
```

## 隐私

Demo 不会连接 Gavanie 的生产服务。

示例聊天、诊断数据、Moments 内容和媒体 fixture 都是本地或合成内容。你自己选择的照片和表情包也只由 Demo 在本地处理。

## License

CompanionChatUI 源码与原创 Demo 资源使用 [MIT License](LICENSE)。

`GavanieMotion.xcframework` **不属于 MIT License 的覆盖范围**。它是单独分发的 proprietary binary，适用独立的 [GavanieMotion Binary License](GAVANIE_MOTION_LICENSE.md)，允许将已发布的 binary 与 CompanionChatUI 一起使用。

资源与源码来源说明见 [NOTICE.md](NOTICE.md)。

---

<a id="english"></a>

# English

## CompanionChatUI

An iMessage-style SwiftUI chat interface for AI companions.

CompanionChatUI is a source release of the chat presentation layer used in Gavanie: conversation lists, grouped message bubbles, a multiline composer, rich message states, Chat Info, local media, appearance controls, and the motion hooks that tie the experience together.

It ships with a runnable local demo. No AI provider, backend, account, memory service, or production data is required.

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
