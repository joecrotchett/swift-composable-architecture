# TrainChat

A small SwiftUI + Composable Architecture (TCA) messaging app — a sample project demonstrating modern iOS architecture, polished design, and a layered testing strategy.

TrainChat is a lightweight messaging client built around two features: threaded **replies** in a chat, and an editable **athlete profile**. It's intentionally scoped as a learning / portfolio piece rather than a shipping product.

## What this demonstrates

- **The Composable Architecture (TCA).** Feature-isolated `@Reducer`s composed through `Scope` / `.forEach` / `.ifLet`, dependencies injected via `@Dependency` clients, and `Tagged` type-safe IDs.
- **SwiftUI.** Modern, thin views driven entirely by store state — `NavigationStack`, `Tab`, programmatic `ScrollPosition`, photo pickers, fluid animations, and Dynamic Type throughout.
- **Clean, polished design.** Native-feeling UI: iMessage-style reply quoting, a slide-in reply pill, two-tone reply bubbles, an edit/save profile flow, and considered empty / loading / error states.
- **Effective Swift Testing.** Test cases chosen with **SVIBE** and organized along the **Agile Testing Pyramid** (see [Testing](#testing)).

## Features

### Reply
- Tap a message's reply arrow to start a reply; the source message highlights and stays lit while you compose.
- A reply-preview pill ("Replying to {Name}" + a one-line preview + a cancel button) sits above the input, and the compose placeholder swaps to "Reply to {Name}".
- Replies are visually distinct: a quoted snippet of the parent above the new text, a blue leading stripe, the author's name in blue, and a 40pt indent.
- Tapping a quoted snippet smooth-scrolls to the source message and briefly flashes it.
- New replies are inserted right after the last sibling reply (or the parent), keeping a thread grouped instead of appended to the end.
- The current user is rendered as "You" (iMessage convention) while still showing their own avatar.

### Profile
- Avatar and banner photo pickers; the avatar also appears next to the current user's messages in chat. Missing photos fall back to initials / a gradient.
- A View → Edit → Cancel / Save flow in the nav bar; Save stays disabled until the draft actually differs from what's saved.
- Three cards: **Personal** (date of birth + auto-calculated Age), **Activity** (athlete type), **About** (bio).
- A mode-aware athlete-type control: a flush label row in view mode, a tappable grid (Runner / Cyclist / Climber / MTB) in edit mode.
- Age derives live from date of birth; the picker is clamped to 13+ years so there's no separate validation pass.
- Considered states: empty bio, long names / long bios, and a save-failure path that preserves the draft and surfaces an inline message.

## Architecture

- **UI:** SwiftUI
- **State management:** [The Composable Architecture (TCA)](https://github.com/pointfreeco/swift-composable-architecture) by Point-Free
- **Dependencies:** injected via TCA's `@Dependency` system (see `ChatClient`, `UserClient`)
- **IDs:** [`Tagged`](https://github.com/pointfreeco/swift-tagged) for type-safe identifiers (`User.ID`, `Message.ID`, etc.)

Each feature is a `@Reducer` struct with `State`, `Action`, and a `body`, plus a matching SwiftUI `View` bound to a `Store`. `AppFeature` composes the child features via `Scope` and routes the tab bar.

```
                       AppFeature
                      /          \
              ChatListFeature   ProfileFeature
                    |                 |
              ChatDetailFeature       UserClient
                /         \          /
        MessageFeature   ChatClient
                \           |
                 iOSModelsKit  ← all features depend on this
```

### Notable engineering decisions

- **Flat `replyTo` over nested `replies`.** A reply stores its parent's ID rather than nesting reply trees. The UX is a single level of indentation, parent lookups stay O(1) against a flat array, and there is one source of truth.
- **A unified `User` model.** Profile and chat share one `User` type instead of a separate `Profile`, so a profile edit immediately reflects in chat (avatar / name) without a re-fetch.
- **Consolidated mock namespace.** Each model exposes a single `mocks` namespace with named fixtures (`User.mocks.alice`), edge-case fixtures (`User.mocks.longNamed`), and an aggregate `all` — so previews and tests share the same realistic data and adding a mock can't silently break a downstream test.

## Testing

Tests use **Swift Testing** (`@Test` / `#expect`) with TCA's `TestStore`.

- **SVIBE for case selection** — each reducer is probed across **S**tates, **V**alidation, **I**nteractions, **B**oundaries, and **E**rrors (e.g. age at the 13-year boundary, a save failure that preserves the draft, transferring the reply highlight between rows).
- **Agile Testing Pyramid** — a broad base of fast, deterministic reducer unit tests (`TestStore` with exhaustive state-delta matching and stubbed dependencies — no sleeps, no network), a thinner layer of feature-composition tests (`AppFeature` ↔ child state mirroring), and SwiftUI `#Preview` variants standing in for the manual / visual tip (two-tone bubbles, the flash animation, truncation, dark mode, empty states).
- **Efficacy over coverage** — tests target behaviors that would ship as real bugs; where exhaustive `TestStore` matching already covers a path, duplicates are skipped.

Test targets (one per feature under test):

- `Tests/AppFeatureTests/`
- `Tests/ChatDetailFeatureTests/`
- `Tests/MessageFeatureTests/`
- `Tests/ProfileFeatureTests/`

## Project structure

```
ios/
├── ios/                          # App target (the iOS binary)
│   ├── iosApp.swift              # @main — constructs the AppFeature store
│   └── Assets.xcassets
├── ios-kit/                      # Swift Package — all feature logic
│   ├── Package.swift
│   ├── Sources/
│   │   ├── AppFeature/           # Top-level tab-bar reducer + view
│   │   ├── ChatListFeature/      # List of chat threads
│   │   ├── ChatDetailFeature/    # Single chat thread (messages + reply composition)
│   │   ├── MessageFeature/       # Single message row (tapbacks, reply, quoted snippet)
│   │   ├── ProfileFeature/       # Profile tab (view + edit)
│   │   ├── ChatClient/           # Dependency client for chat data
│   │   └── UserClient/           # Dependency client for user data
│   └── Tests/                    # One test target per feature
└── ios-models-kit/               # Swift Package — shared value types
    └── Sources/
        ├── Chats/                # ChatThread
        ├── Messages/             # Message, Tapback
        └── Users/                # User, AthleteType
```

## Requirements

- Xcode 16.0 or later
- macOS Sequoia (15.0) or later
- iOS 17+ deployment target, Swift 6 toolchain (Swift tools 6.1)

## Running the app

1. From this `ios/` directory, open the project:
   ```bash
   open ios.xcodeproj
   ```
2. Xcode resolves the Swift Package Manager dependencies automatically.
3. Select the `ios` scheme and run on a simulator or device.

## Running tests

From Xcode, run **Product → Test** (`Cmd+U`) to run every target, or select an individual test scheme (`AppFeatureTests`, `ChatDetailFeatureTests`, `MessageFeatureTests`, `ProfileFeatureTests`). The `ios-kit` package tests can also be run from the command line:

```bash
cd ios-kit && swift test
```

## Out of scope

This is a focused sample, so a few things a shipping app would need are deliberately left out:

- **Single-level threading** — replies are one level deep, not nested trees.
- **In-memory state only** — nothing persists across launches.
- **Local image data** — avatars and banners are in-memory `Data`, not remote-stored.
- **English string literals** — no localization / string catalogs.
- **Inline styling** — styling is inline per feature rather than a shared DesignSystem module.

## What I'd add with more time

- **Per-field profile validation** — inline field errors instead of only a disabled Save button.
- **Persistence** — saved profile, in-progress edits, and reply / scroll state surviving relaunch.
- **Remote avatar & banner storage** — URL + thumbnail with uploads as separate effects, plus a small stock-banner library as a fallback.
- **Multi-level threading** — deeper reply trees if the product wanted them.
- **Send-message autoscroll** — jump to a newly sent message when scrolled up reading history.
- **Editing / deleting messages** — standard chat affordances.
- **Localization** — route all strings through string catalogs.
- **A proper DesignSystem module** — named color / spacing / typography tokens and reusable components (the two-tone bubble, quoted-snippet card, circular action button) to enforce consistency.
