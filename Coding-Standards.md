# Coding Standards

Engineering conventions for this project — Swift, SwiftUI, and The Composable Architecture (TCA). New code should follow these patterns. Consistency within an existing file beats a unilateral migration.

## Guiding principle

Code adheres to Apple's Human Interface Guidelines and App Review guidelines, and favors clean, idiomatic, maintainable Swift/SwiftUI.

## Core instructions

- Target iOS 17.0 (matches `ios-kit/Package.swift` and `ios-models-kit/Package.swift`). Do not raise the deployment target.
- Swift 6 with modern Swift concurrency. Always choose async/await APIs over closure-based variants whenever they exist.
- SwiftUI + The Composable Architecture (TCA 1.20+) is the source of truth for state. Use TCA `@Reducer` / `@ObservableState` for feature state — do not introduce parallel `@Observable` engine classes for the same data.
- This project uses TCA with Swift Package Manager — there is no Tuist, no `Project.swift`, and no Capability/Foundation layer split.
- Do not introduce third-party frameworks without good reason. The only dependencies are `swift-composable-architecture`, `swift-tagged`, and the local `ios-models-kit` package.
- Avoid UIKit unless it provides a cleaner, more robust solution.

## Swift instructions

- `@Observable` classes must be marked `@MainActor` unless the project has Main Actor default actor isolation. Flag any `@Observable` class missing this annotation.
- All shared data should use `@Observable` classes with `@State` (for ownership) and `@Bindable` / `@Environment` (for passing).
- Strongly prefer not to use `ObservableObject`, `@Published`, `@StateObject`, `@ObservedObject`, or `@EnvironmentObject` unless they are unavoidable, or if they exist in legacy/integration contexts when changing architecture would be complicated.
- Assume strict Swift concurrency rules are being applied.
- Prefer Swift-native alternatives to Foundation methods where they exist, such as using `replacing("hello", with: "world")` with strings rather than `replacingOccurrences(of: "hello", with: "world")`.
- Prefer modern Foundation API, for example `URL.documentsDirectory` to find the app’s documents directory, and `appending(path:)` to append strings to a URL.
- Never use C-style number formatting such as `Text(String(format: "%.2f", abs(myNumber)))`; always use `Text(abs(change), format: .number.precision(.fractionLength(2)))` instead.
- Prefer static member lookup to struct instances where possible, such as `.circle` rather than `Circle()`, and `.borderedProminent` rather than `BorderedProminentButtonStyle()`.
- Never use old-style Grand Central Dispatch concurrency such as `DispatchQueue.main.async()`. If behavior like this is needed, always use modern Swift concurrency.
- Filtering text based on user-input must be done using `localizedStandardContains()` as opposed to `contains()`.
- Avoid force unwraps and force `try` unless it is unrecoverable.
- Never use legacy `Formatter` subclasses such as `DateFormatter`, `NumberFormatter`, or `MeasurementFormatter`. Always use the modern `FormatStyle` API instead. For example, to format a date, use `myDate.formatted(date: .abbreviated, time: .shortened)`. To parse a date from a string, use `Date(inputString, strategy: .iso8601)`. For numbers, use `myNumber.formatted(.number)` or custom format styles.
- Always use `Codable` (`Decodable`/`Encodable`) structs for JSON parsing — never use `JSONSerialization` with manual `as? [String: Any]` casting. Use `JSONDecoder` with `.keyDecodingStrategy = .convertFromSnakeCase` when an API returns snake_case keys. Keep Codable response types `private` in the implementation layer.

## Swift concurrency instructions

- Approachable Concurrency: code runs single-threaded by default, async functions stay on the calling actor. Concurrency is opt-in, not accidental.
- `@Observable` engine classes must be `@MainActor`. All UI-driving state lives on the main actor.
- Use `@concurrent` only for CPU-intensive work (image processing, compression, complex computation). Profile before offloading — most async code does not need background execution.
- Prefer structured concurrency (`withTaskGroup`, `withThrowingTaskGroup`) over unstructured `Task {}` loops. Use `Task {}` only for fire-and-forget work or bridging from sync to async.
- Never use `@unchecked Sendable` to silence compiler errors — it hides real data races. Use actors, value types, or `sending` parameters instead. The only legitimate use is for types with internal locking that are provably thread-safe.
- If an API offers both `async`/`await` and closure-based variants, always use `async`/`await`.
- Use `Task.sleep(for:)` never `Task.sleep(nanoseconds:)`.
- Capability protocol types must be `Sendable` for safe cross-actor usage (e.g., `public protocol AuthenticationClient: Sendable`).
- Use isolated conformances (`extension MyType: @MainActor SomeProtocol`) for MainActor types conforming to non-isolated protocols — don't use `nonisolated` workarounds.
- If the compiler reports a data race, the code has a real concurrency issue — fix the code, don't suppress the diagnostic.

## SwiftUI instructions

- Always use `foregroundStyle()` instead of `foregroundColor()`.
- Always use `clipShape(.rect(cornerRadius:))` instead of `cornerRadius()`.
- Always use the `Tab` API instead of `tabItem()`.
- Never use the `onChange()` modifier in its 1-parameter variant; either use the variant that accepts two parameters or accepts none.
- Never use `onTapGesture()` unless you specifically need to know a tap’s location or the number of taps. All other usages should use `Button`.
- Never use `UIScreen.main.bounds` to read the size of the available space.
- Do not break views up using computed properties; place them into new `View` structs instead.
- Do not force specific font sizes; prefer using Dynamic Type instead.
- Use the `navigationDestination(for:)` modifier to specify navigation, and always use `NavigationStack` instead of the old `NavigationView`.
- If using an image for a button label, always specify text alongside like this: `Button("Tap me", systemImage: "plus", action: myButtonAction)`.
- When rendering SwiftUI views, always prefer using `ImageRenderer` to `UIGraphicsImageRenderer`.
- Don’t apply the `fontWeight()` modifier unless there is good reason. If you want to make some text bold, always use `bold()` instead of `fontWeight(.bold)`.
- Do not use `GeometryReader` if a newer alternative would work as well, such as `containerRelativeFrame()` or `visualEffect()`.
- When making a `ForEach` out of an `enumerated` sequence, do not convert it to an array first. So, prefer `ForEach(x.enumerated(), id: \.element.id)` instead of `ForEach(Array(x.enumerated()), id: \.element.id)`.
- When hiding scroll view indicators, use the `.scrollIndicators(.hidden)` modifier rather than using `showsIndicators: false` in the scroll view initializer.
- Use the newest ScrollView APIs for item scrolling and positioning (e.g. `ScrollPosition` and `defaultScrollAnchor`); avoid older scrollView APIs like ScrollViewReader.
- Keep views thin: derive what you can from `store.state`; put logic in the reducer. Do not add a parallel `@Observable` engine — TCA's `@ObservableState` already gives you observation through the store.
- Avoid `AnyView` unless it is absolutely required.
- This codebase has **no DesignSystem module**. Colors, spacing, and typography are inline (e.g. `Color.gray.opacity(0.3)`, `.padding(12)`). Match the existing inline style rather than introducing a token system. If you find yourself copy-pasting the same styling across three or more sites, extract a small `View` / `ViewModifier` / `ButtonStyle` in the relevant feature target — do not spin up a new package or shared module for it.
- Some existing views use pre-iOS-26 SwiftUI APIs (`foregroundColor`, `cornerRadius`, `.tabItem { Label(...) }`, `.fontWeight(.medium)`). When adding *new* code, prefer the modern equivalents (`foregroundStyle`, `clipShape(.rect(cornerRadius:))`, `Tab(...)`, `.bold()`) — but do not unilaterally migrate existing views; consistency within an existing view file beats mixed styles.

## SwiftUI Preview instructions

Previews are the primary visual verification tool for views — complementing reducer unit tests.

- Every view file must have at least one `#Preview` block. Models and helpers don't need previews.
- For views with async operations or multiple states, provide named preview variants: `#Preview("Chat List") { }`, `#Preview("Chat List - Empty") { }` (see `ChatListFeature.swift` for the established pattern).
- Configure dependencies per preview using TCA's `.dependency(\.x, .previewValue)` / `.empty` overrides on the `Store` builder. **Never use `.liveValue` in a preview** — it sleeps and uses live mocks.
- Each `@DependencyClient` should expose `previewValue` (deterministic, no sleep) and, where it makes sense, `empty` (returns no data) for empty-state previews. See `ChatClient.empty` for the pattern.
- Use realistic mock data from `iOSModelsKit` (`User.mocks`, `Message.mocks`, `ChatThread.mocks`) — not "Test" or placeholder strings.
- Wrap views using navigation APIs in `NavigationStack { }` in their preview if the parent normally provides one.
- Mock data and previews are intentionally co-located with the type / feature in this codebase — there is no separate `TestSupport` target. Do not introduce one.

## Styling instructions

- Always use the existing styling implemented in other features as a reference, to maintain a consistent look. The codebase leans on system colors and Dynamic Type fonts — match that vocabulary.
- Never use `.font(.system(size:))` with hardcoded point sizes — use Dynamic Type styles (`.title`, `.headline`, `.subheadline`, `.body`, `.caption`, `.caption2`) to support accessibility.
- Repeated styling patterns (button styles, card containers) should be extracted into a `ButtonStyle` or `ViewModifier` inside the feature target that uses them. If a second feature needs the same component, lift it to the lowest shared target — don't create a new package for it.
- Prefer SF Symbols (`Image(systemName:)`) for iconography. The codebase already uses `message.fill`, `person.fill`, `paperplane.fill`, `face.smiling`, `arrowshape.turn.up.left` — pick from the same vocabulary when possible.

## Security

- Store sensitive data (tokens, passwords, API keys) in Keychain, never in `UserDefaults`, `@AppStorage`, or files. Choose the correct `kSecAttrAccessible` value for each item's use case.
- Never hardcode secrets or API keys in source. Use `#error` placeholders for keys that must be configured per-environment.
- Use CryptoKit for all cryptographic operations (not CommonCrypto). Use AES-GCM with 256-bit keys for encryption; store keys in Keychain or Secure Enclave.
- When using Face ID / Touch ID, always include `NSFaceIDUsageDescription` in Info.plist and provide a passcode fallback.
- Keep ATS enabled. Never set `NSAllowsArbitraryLoads = true`. Use exception domains only for third-party servers that cannot be upgraded.
- Never log sensitive data (tokens, passwords, PII) at any log level. Clear sensitive `Data` from memory after use.
- Validate all user-provided URLs and file paths against allowed schemes and directories.
- Include `PrivacyInfo.xcprivacy` with all required-reason API declarations. Ensure third-party SDKs include their own privacy manifests.
- Be practical — match security posture to the app's threat model. Don't over-engineer security for data that isn't sensitive.

## User feedback

- Never show raw technical errors to users — no `Error.localizedDescription`, SDK error codes, or HTTP status codes in UI.
- Every error message must be actionable: tell the user what they can do (retry, try again later), not just what went wrong.
- Match feedback level to severity: inline for field validation, banner/toast for transient results, alert only when a decision is required.
- Use plain, empathetic language. Keep messages concise — one sentence for the problem, one for the action.
- Some reducers log errors to `print()` and silently set `isLoading = false` (see `ChatListFeature.chatThreadsResponse(.failure)`). When you add new error paths, replace these `// TODO: Handle error` stubs with a small surface-level error state in `State` (e.g. `var errorMessage: String?`) and a corresponding `ContentUnavailableView` or inline banner in the view. Don't ship features that silently swallow errors.
- Provide recovery paths: retry buttons for transient failures, clear empty-state messaging via `ContentUnavailableView`.

## Refactoring

- We practice "refactor-as-you-go" engineering to keep the codebase maintainable as it changes. When making changes, identify any opportunities to refactor.
- Be practical, don't be a purist. Only refactor when the current code creates a real maintenance burden or violates TCA rules (e.g. do not extract abstractions for one-time code, create modules for utilities used by only one feature, etc.).
- Ensure code lives in the correct TCA components.
- Extract computed property subviews into separate `View` structs — never hide views behind computed properties.
- Before moving any file or type, search the entire codebase for all consumers and plan import updates.
- Never leave the project in a non-buildable state between refactoring steps.

## Testing

- **Framework**: Swift Testing (`@Test`, `#expect`) for all tests.
- **Test naming**: Use `@Test("Given X, when Y, then Z")` display names with short camelCase function names. Never use backtick raw identifiers for test names.
- **Test behavior, not implementation**: assert observable outcomes (state changes, effects produced), not internal details. For TCA, that means using `TestStore` and asserting state mutations and emitted actions.
- **Test target placement**: each feature with tests has its own `.testTarget` in `ios-kit/Package.swift`. New tested features should add a matching `Tests/<Feature>Tests/` folder and a corresponding `.testTarget` entry. Never put tests for one feature in another feature's test target.
- **Fakes**: this codebase uses TCA's `@DependencyClient`-generated `testValue` (unimplemented closures that fail any test that hits them) plus hand-written `previewValue` / `empty` for previews. There is no separate `TestSupport` package. To stub a single dependency in a test, use `withDependencies { $0.chatClient.fetchMessages = { _ in [] } }` or pass overrides into the `TestStore`.
- **`@MainActor` test structs**: test structs are `@MainActor` — `TestStore` is main-actor isolated.
- **SVIBE methodology**: identify test cases using States, Validation, Interactions, Boundaries, Errors.
- **Risk-based coverage**: prioritize reducer state transitions, error handling, and business rules (e.g. age calculation, reply association). Don't test SwiftUI framework behavior or trivial getters.
- **Golden rule**: tests verify *expected* behavior. If a test fails, fix the code, not the test.

## Comments and localization

- Add doc comments (`///`) on public types and on non-obvious computed properties (see `ChatThread.displayTitle` for the established style). Keep inline comments to *why*, not *what*.
- Match the existing file header style: a short banner with filename, package name, author, and date.
- Use English string literals in SwiftUI views (e.g. `Text("Profile")`, `Button("Send")`). There is no `Localizable.xcstrings` file; localization is out of scope for this sample.

## TCA conventions in this codebase

These are patterns observed across `AppFeature`, `ChatListFeature`, `ChatDetailFeature`, and `MessageFeature`. Match them when adding new features.

**Reducer shape**

```swift
@Reducer
public struct SomeFeature {
    public init() {}

    @ObservableState
    public struct State: Equatable {
        // …
        public init() {}
    }

    public enum Action: BindableAction {
        case binding(BindingAction<State>)
        case onAppear
        case somethingResponse(Result<Thing, Error>)
        // …
    }

    @Dependency(\.someClient) var someClient

    public var body: some ReducerOf<Self> {
        BindingReducer()

        Reduce { state, action in
            switch action {
            case .binding:
                return .none
            // …
            }
        }
    }
}
```

- Always declare `public init() {}` on the reducer and `public init() {}` (or a parameterized one) on `State`.
- Prefer `BindableAction` + `BindingReducer()` for any feature whose view binds text fields, pickers, etc. — even if the feature only has one binding today, it's the established shape.
- Place `@Dependency` declarations on the reducer, not the view. The one exception is `ChatDetailView`, which reads `userClient.cachedUsers()` synchronously to avoid threading a dictionary through state — match that pattern only for cheap synchronous lookups.
- For async loads, use the `Result { try await … }` envelope pattern (see `ChatListFeature.onAppear`) so success and failure both flow through one `*Response` action.
- Capture state into the closure with `[threadId = state.chatThread.id]` rather than referencing `state` inside `.run`.
- Child features compose via `Scope(state:action:) { ChildFeature() }` and `.ifLet(\.$childState, action: \.child) { ChildFeature() }` for `@Presents` state. List-of-children uses `.forEach(\.rows, action: \.row) { RowFeature() }`.

**View shape**

```swift
public struct SomeView: View {
    @Bindable var store: StoreOf<SomeFeature>

    public init(store: StoreOf<SomeFeature>) {
        self.store = store
    }

    public var body: some View {
        NavigationStack {
            // body
            .onAppear { store.send(.onAppear) }
        }
    }
}
```

- Always `@Bindable var store` (not `let`) so two-way bindings to `@ObservableState` work.
- Always provide a `public init(store:)` — required so other modules can construct the view.
- Top-level views own a `NavigationStack`. Child detail views presented via `.sheet(item:)` or `navigationDestination` should *not* nest another `NavigationStack` unless they will also be used standalone.

**Loading / empty states**

- Loading: `ProgressView()` centered with `.frame(maxWidth: .infinity, maxHeight: .infinity)` (see `ChatListView`).
- Empty: `ContentUnavailableView("No X", systemImage: "…", description: Text("…"))`.
- Error: prefer `ContentUnavailableView` for a full-screen error and an inline banner for partial failures.

**Subview extraction**

- Extract row views, cell views, and reusable bits into separate `View` structs (see `ChatThreadRowView`, `TapbackView`). Never hide views behind computed properties.
- File-private subviews can live in the same file as their parent view; keep them `internal` (no `public`) unless another module imports them.

## Dependency client pattern

Every dependency client in this codebase looks like this:

```swift
@DependencyClient
public struct SomeClient: Sendable {
    public var fetchSomething: @Sendable () async throws -> Thing
    public var doSomething: @Sendable (Thing.ID) async throws -> Void
}

extension DependencyValues {
    public var someClient: SomeClient {
        get { self[SomeClient.self] }
        set { self[SomeClient.self] = newValue }
    }
}

extension SomeClient: DependencyKey {
    public static let liveValue   = Self( /* mock implementation, with Task.sleep to simulate latency */ )
    public static let testValue   = Self()                       // unimplemented — fails on call
    public static let previewValue = Self( /* deterministic, no sleep */ )
    public static let empty       = Self( /* returns no data, for empty-state previews */ )
}
```

- Every closure is `@Sendable` and most are `async throws`. Synchronous accessors (e.g. `currentUserId`, `cachedUsers`) are fine for cheap, never-failing reads.
- Always use `Task.sleep(for: .seconds(…))`, never `Task.sleep(nanoseconds:)`.
- Add an `empty` static when the feature has an empty state worth previewing (chat list, profile with no bio, etc.).
- Place each new client in its own SPM target under `ios-kit/Sources/<Name>Client/` and add a corresponding library + target entry in `ios-kit/Package.swift`.

## Models (ios-models-kit) conventions

- All model types are `public struct … : Equatable, Identifiable, Sendable`. No classes, no reference types.
- IDs are `public typealias ID = Tagged<Self, UUID>` (or `Tagged<Self, String>` for stable external IDs like `User.ID`). Never use bare `UUID` or `String` for an identifier.
- Properties use `let` by default; only switch to `var` if a feature genuinely mutates the field in place (see `Message.tapbacks`).
- Provide a designated `public init` with sensible defaults: `id: ID = .init(UUID())`, optional fields default to `nil`, dates default to `Date()`, collections default to empty.
- Mock data lives in a `// MARK: - Mock Data` extension at the bottom of the file via a single `mocks` namespace: named fixtures (`User.mocks.alice`), edge-case fixtures (`User.mocks.longNamed`), and an aggregate `all` array. Keep them realistic — names, bios, timestamps relative to "now".
- New profile-related types (athlete type enum, etc.) belong in `ios-models-kit` next to `User.swift`, not in `ProfileFeature`.

## Module dependency map

```
                       AppFeature
                      /          \
              ChatListFeature   ProfileFeature
                    |                 |
              ChatDetailFeature       UserClient
                /         \          /
        MessageFeature   ChatClient
                \           |
                 \          |
                  iOSModelsKit  ← all features depend on this
```

- Do not introduce circular imports. `MessageFeature` is intentionally a leaf — it does not import `ChatDetailFeature` or any client.
- A client target (`ChatClient`, `UserClient`, future `ProfileClient`) depends only on `iOSModelsKit` + TCA + Tagged. It must not import any feature target.
- When adding a new feature target, mirror the `path: "Sources/<Name>"` convention and add it to `ios-kit/Package.swift` as both a `.library` product and a `.target`.
