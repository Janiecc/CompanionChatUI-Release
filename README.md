# CompanionChatUI

<a href="https://github.com/DasterProkio/awesome-ai-companion"><img src="https://raw.githubusercontent.com/DasterProkio/awesome-ai-companion/main/assets/featured-in-awesome-ai-companion.png" alt="Featured in Awesome AI Companion" height="24"></a>

一个面向 AI 陪伴场景的 iMessage 风格 SwiftUI 聊天界面。

CompanionChatUI 是一个可以独立运行的聊天 UI 项目，包含会话列表、消息气泡、多行输入框、发送状态、Thought Process / Tool Calling、照片与表情包、Chat Info、壁纸与 Liquid Glass，以及完整动效的公开接入层。

它自带本地 Demo，不需要 API Key，不需要后端，也不会连接任何生产服务。clone 下来就可以直接看界面和交互。

**[English version ↓](#english)**

## Demo

[![CompanionChatUI demo](Docs/Demo/companionchatui-demo-cover.png)](Docs/Demo/companionchatui-demo.mp4)

一个简短的本地 Demo，展示了 Chat List、Chat Window、multiline send、Large Emoji、media/sticker、Thought Process / Tool Calling 以及 Chat Info。

> 点击封面查看演示视频（本地 Demo，使用合成/本地数据录制）。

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

CompanionChatUI 的 SwiftUI 界面、展示模型、本地数据源和 adapter 以 **source-available（源码可见）** 方式发布。

核心动画实现没有一起开放源码，而是通过单独发布的 proprietary XCFramework 提供。发送路径、几何计算、时间曲线、复杂 handoff、撤回 Shader、键盘 / transcript 协调等实现都留在 binary 内部；公开仓只保留语义化调用接口。

这样既可以直接体验完整动效，也不会把动画实现和 UI 层绑死。

```text
本地 Demo 数据
      ↓
SwiftUI UI / 状态
      ↓
ChatMotion adapter
      ↓
Proprietary Motion XCFramework
```

默认配置会通过 SwiftPM 自动获取仓库 Release 中固定版本的 motion binary。

如果你只想运行源码可见部分，也可以启用 compatibility mode；此时不会加载 proprietary binary，而是使用系统效果和公开 fallback。

## 环境要求

- iOS 26.0+
- macOS 26.0+（运行 Swift package tests）
- 支持 Swift 6.2+ toolchain 的 Xcode

当前 motion binary 包含：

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

`Package.swift` 会默认解析已经固定版本和 checksum 的 motion release。

### Compatibility Mode

如果不想加载 proprietary motion binary：

```sh
mkdir -p Vendor
touch Vendor/.fallback
```

建议在首次 package resolution 前创建 `Vendor/.fallback`，然后再打开工程并 resolve / build。

如果当前 checkout 已经解析过带 proprietary motion binary 的配置，Xcode / SwiftPM 可能继续沿用已有 package graph。此时请先重置 Xcode 的 package cache，或使用一个 fresh checkout，再启用 compatibility mode。

删除 `Vendor/.fallback` 后，如 Xcode 仍沿用旧的 package graph，同样需要重新解析 package 或清理对应缓存后再恢复完整动效版本。

## 测试

运行公开的 presentation / state tests：

```sh
swift test
```

Demo 工程中还包含覆盖 Chat List → Chat Window → Chat Info 主流程的 UI Tests。

## 这个仓库是什么，又不是什么

CompanionChatUI 是一个**可以直接运行的聊天呈现层参考实现**，不是完整 AI 陪伴产品，也不是一个开箱即用、已经接好模型和后端的聊天 SDK。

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
- production backend / gateway
- 长期记忆运行时
- MCP / agent runtime
- 登录、认证与 credential 生命周期
- production diagnostics 的传输与持久化
- 真实聊天、Prompt、Memory、身份信息或生产服务地址

更完整的源码公开 / 私有边界见 [OPEN_SOURCE_SCOPE.md](OPEN_SOURCE_SCOPE.md)。

## 项目结构

```text
Demo/
  ChatDemo/             可直接运行的 SwiftUI Demo
  ChatDemoUITests/      主要交互流程测试

Sources/
  ChatMotion/           公开 motion adapter 与 fallback

Tests/
  ChatCoreTests/        presentation / state tests

Package.swift           SwiftPM + proprietary motion binary target
OPEN_SOURCE_SCOPE.md    源码公开边界说明
NOTICE.md               资源与源码来源说明
```

## 隐私

Demo 不会连接任何生产服务。

示例聊天、诊断数据、Moments 内容和媒体 fixture 都是本地或合成内容。你自己选择的照片和表情包也只由 Demo 在本地处理。

## License

CompanionChatUI 源码与原创 Demo 资源采用 [CompanionChatUI Source-Available License 1.0](LICENSE)。允许个人学习、研究、评估和非商业项目使用、修改与按许可再分发；**商业用途，以及把源码 / UI kit / template / SDK 重新打包出售，都需要另行取得书面授权。** 这不是 OSI open-source license。

随 Release 分发的 motion XCFramework 适用独立的 [Motion Binary License](GAVANIE_MOTION_LICENSE.md)，不属于源码许可的覆盖范围。

资源与源码来源说明见 [NOTICE.md](NOTICE.md)，项目来源标识见 [PROVENANCE.md](PROVENANCE.md)。

---

<a id="english"></a>

# English

## CompanionChatUI

An iMessage-style SwiftUI chat interface for AI companions.

CompanionChatUI is a standalone chat UI project built with SwiftUI. It includes conversation lists, grouped message bubbles, a multiline composer, delivery states, Thought Process / Tool Calling presentation, photos and stickers, Chat Info, wallpapers, Liquid Glass, and a public integration layer for its motion system.

It ships with a runnable local demo. No API key, backend, account, memory service, or production data is required.

A short local demo is available above. Click the cover image to watch the video.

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

The SwiftUI hierarchy, display models, demo data source, and adapter layer are released as **source-available** code.

The core animation implementation is distributed separately as a proprietary XCFramework. Send geometry, timing curves, complex handoffs, recall shader work, and keyboard/transcript choreography remain inside the binary, while the public repository exposes only semantic integration APIs.

```text
Local demo data
      ↓
SwiftUI presentation
      ↓
ChatMotion adapter
      ↓
Proprietary Motion XCFramework
```

The default build resolves the pinned motion binary from the repository release through SwiftPM.

A compatibility mode is also available and builds without the proprietary binary, using the public fallback presentation paths instead.

## Requirements

- iOS 26.0 or later
- macOS 26.0 or later for Swift package tests
- Xcode with a Swift 6.2 or later toolchain

The current motion binary contains arm64 slices for iPhoneOS and the iOS Simulator SDK.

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

SwiftPM resolves the pinned motion release automatically through `Package.swift`.

### Compatibility mode

To build without the proprietary motion binary:

```sh
mkdir -p Vendor
touch Vendor/.fallback
```

Create `Vendor/.fallback` before the first package resolution when possible, then open the project and resolve/build normally.

If the current checkout has already resolved the proprietary motion binary, Xcode / SwiftPM may continue using the existing package graph. In that case, reset the relevant Xcode package cache or use a fresh checkout before enabling compatibility mode.

When removing `Vendor/.fallback` to return to the full-motion configuration, re-resolve the package or clear the corresponding cache if Xcode keeps using the previous package graph.

## Tests

Run the platform-independent presentation/state tests with:

```sh
swift test
```

The demo project also contains UI tests for the main Chat List → Chat Window → Chat Info flow.

## What this repository is — and is not

CompanionChatUI is a **presentation-layer reference and runnable demo**, not a complete AI companion product or a turnkey chat SDK with model/backend integration already included.

Included:

- SwiftUI chat presentation
- local conversation state and deterministic fixtures
- media presentation
- Chat Info presentation
- public motion adapter
- fallback behavior and tests

Not included:

- AI provider integration
- production backend / gateway
- long-term memory runtime
- MCP / agent runtime integration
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

Package.swift           SwiftPM + proprietary motion binary target
OPEN_SOURCE_SCOPE.md    Public/private extraction boundary
NOTICE.md               Asset and source notes
```

## Privacy

The demo does not contact any production service.

Sample conversations, diagnostics, Moments content, and media fixtures are synthetic/local. User-selected photos and stickers are processed and stored locally by the demo.

## Licensing

The CompanionChatUI source and original demo artwork are available under the [CompanionChatUI Source-Available License 1.0](LICENSE). Personal, educational, research, evaluation, and other non-commercial use and modification are permitted subject to the license; **commercial use and resale/repackaging as source, templates, UI kits, starter kits, or SDKs require separate written permission.** This is not an OSI open-source license.

The motion XCFramework distributed with the release is proprietary and governed separately by the [Motion Binary License](GAVANIE_MOTION_LICENSE.md).

Asset and source provenance notes are documented in [NOTICE.md](NOTICE.md) and [PROVENANCE.md](PROVENANCE.md).
