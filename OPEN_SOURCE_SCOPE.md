# CompanionChatUI v0.1 source-available scope

An iMessage-style SwiftUI chat interface for AI companions.

The demo follows Chat List → Chat Window → Chat Info. A local adapter supplies the conversations, replies, and Chat Info display data for that flow.

## A. Included in the source-available release

- Chat List keeps the current heading, rows, previews and Chat Settings entry. The demo owns new, open, rename, delete, pin, mute and unread state locally. The binary provides swipe, reveal and rebound behavior. The row and action button presentation stays in the source app.
- Chat Window keeps the current message grouping, bubble and tail presentation, composer, 1–3 Large Emoji sizing, Thought Process, Tool Calling, outgoing status, attachment and sticker panels, photo picker and presentation, wallpaper, Liquid Glass and basic message actions.
- Chat Info uses the existing Chat Info view as the source for its tabs, information cards, context and cache presentation, wallpaper controls, portrait and model menu. Public display models and synthetic values supply the data. Only presentation from embedded subviews belongs here.
- Chat Settings keeps the visual settings for wallpapers and Liquid Glass. System frameworks handle photo access and the demo stores imported media locally.
- Pure UI helpers and tests needed by these screens may be shared. Assets are limited to system symbols and neutral originals created for the demo.

## B. Excluded

- Gateway, Owner BFF, Memory Vault, MCP Bridge, Codex runtime, SIWC, provider integrations, auth and credential lifecycle, production diagnostics transport and storage, deployment, database schema and migrations.
- Memories, Echoes, Dream, Journal, Me, Prompt Editor, Reading Companion and unrelated screens.
- Real conversations, prompts, memories, identities, provider/account identifiers, service origins, signing and provisioning information, developer paths and local configuration.
- Existing photo fixtures, avatars, wallpaper images, wordmarks, tarot, app branding and other resources without confirmed redistributable rights.
- Send flight and glyph handoff, animated tail retirement, incoming reveal and optics, recall dissolve and shaders, membrane and removal choreography, custom swipe state and motion, keyboard and transcript choreography, motion-driven photo transitions and Chat Info aperture choreography. These implementations stay in the private framework target. The default demo uses the compiled binary when it is installed locally.

## C. Dependencies and disposition

| Source dependency | Role in the original UI | Extraction decision |
| --- | --- | --- |
| App shell, Chat home factory and conversation index | Navigation and list mutations | Keep the list and its row presentation. Use the list's own navigation stack and a local source for mutations and previews. |
| Chat Gateway connection, transcript snapshot runtime, owner session | Reply delivery, history and lifecycle | Use local transcripts, acknowledgements, thoughts, tools and deterministic replies behind the data source. The views consume display state and stable event IDs. |
| Owner diagnostics snapshots and runtime model configuration | Populate model controls and the current conversation's information cards and drill-downs | Keep the Chat Info component and its card hierarchy. Inject model choices, conversation history, context, injection and cache display values. Production adapters must supply these same fields from real data. Missing fields require a documented contract gap. |
| Appearance store, bundled wallpapers and avatars | Shared wall and color selection, tint, and photo customization | Keep visual settings and local imports. Use original neutral backgrounds and system avatar symbols in the demo. |
| Chat Info Moments | Existing embedded tab and sample interactions | Keep the tab's presentation and use synthetic local entries. Private fixture content and external images stay out. |
| Send morph, input follow, live incoming, recall and swipe implementations | Geometry, timing and animation execution | Keep the display state and hierarchy in source. Supply the running effects through the proprietary XCFramework. Use system effects only for the compatibility build and Reduce Motion paths. |
| Reference projects | Visual, geometry and interaction references | Review provenance of retained sections. Include attribution if a section actually derives from external code. Leave unresolved code out of the release. |

### Chat Info adapter contract

The adapter supplies the current model label, selectable model and quality options, conversation history, injection summary and records, context totals with units and category breakdown, and cached/uncached counts from the same conversation scope. The view formats the counts and computes the cache fraction. Sample values are supplied by the demo adapter. A production integration must use this same view and bring a verified field mapping. Missing diagnostics are reported at the contract boundary before any integration changes.

### Current integration gaps

The formal app has no production source for Chat Info's Moments feed. A production integration needs its own feed contract for post identity and timestamps, author, text, media, reactions and comments. The demo adapter supplies synthetic entries. The production history entry currently has no in-page history browser. The demo supplies its already-local transcript to the history destination. Production model and diagnostics mapping are outside v0.1.
