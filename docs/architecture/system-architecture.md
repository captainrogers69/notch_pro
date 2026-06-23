# Notch Pro — System Architecture

*Builds on `docs/architecture/tech-stack-decision.md` (pure native, locked), `docs/strategy/product-strategy.md` (MVP/V2/V3, locked), and the verified spike at `Spikes/WindowLevelSpike/Sources/WindowLevelSpike/AppDelegate.swift`. Every module boundary below traces to either a locked constraint, an MVP scope line, or a named competitor failure (NotchNook, Boring Notch, Alcove).*

---

## 1. High-Level Architecture Diagram

```mermaid
flowchart TB
    subgraph EXT["External Integrations"]
        OS[macOS APIs<br/>NSScreen/MediaRemote/Carbon/EventKit/IOKit]
        AI[Claude / OpenAI APIs<br/>BYO key, v1]
        LIC[License Server<br/>Paddle/custom REST]
        UPD[Sparkle Appcast<br/>static feed, CDN]
        TEL[TelemetryDeck / Sentry<br/>opt-in only]
    end

    subgraph APP["NotchPro.app — single process, single Xcode project"]

        subgraph CORE["NotchCore (engine layer — no UI imports except AppKit primitives)"]
            WC[NotchWindowController<br/>window level/collectionBehavior/geometry]
            HK[HotkeyManager<br/>Carbon RegisterEventHotKey]
            MR[MediaRemoteController<br/>MPNowPlayingInfoCenter]
            GEO[NotchGeometryProvider<br/>safeAreaInsets/auxiliaryArea, per-display]
            BUS[EventBus<br/>AppEvent publisher, Combine/AsyncStream]
            STATE[AppState<br/>@Observable, single source of truth]
        end

        subgraph WIDGETS["WidgetKit (internal plugin layer)"]
            WPROTO[Widget protocol + WidgetRegistry]
            W1[MediaWidget]
            W2[CalendarWidget]
            W3[FileShelfWidget]
            W4[AIActionWidget]
            W5["(v2) NotificationsWidget"]
            W6["(v2) LiveActivityWidget"]
        end

        subgraph SERVICES["Cross-cutting Services"]
            SET[SettingsStore<br/>UserDefaults + Keychain]
            LICM[LicenseManager<br/>key validation, device binding]
            ANLY[AnalyticsClient<br/>opt-in gate + event allowlist]
            UPDM[UpdateController<br/>Sparkle wrapper]
            AIENG[AIActionEngine<br/>prompt templates, provider routing]
        end

        subgraph UI["Presentation Layer (SwiftUI, AppKit hosting only)"]
            NUI[NotchUI<br/>pill/island shapes, card renderer]
            SUI[SettingsUI]
            PUI[PaywallUI / Onboarding]
        end
    end

    OS -->|notifications, KVO| GEO
    OS -->|hotkey events| HK
    OS -->|now-playing change| MR
    HK -->|.hotkeyPressed| BUS
    MR -->|.nowPlayingChanged| BUS
    GEO -->|.displayConfigChanged| BUS
    BUS --> STATE
    STATE -->|@Observable read| W1 & W2 & W3 & W4 & W5 & W6
    BUS -->|.hotkeyPressed(aiAction)| AIENG
    AIENG -->|HTTPS, user's key| AI
    AIENG -->|.aiResultReady| BUS
    BUS -->|.aiResultReady| W4
    W1 & W2 & W3 & W4 & W5 & W6 -->|conform to| WPROTO
    WPROTO --> NUI
    WC --> NUI
    LICM -->|gates| AIENG
    LICM <-->|activate/validate| LIC
    SET --> LICM
    SET --> SUI
    UPDM <--> UPD
    ANLY -.->|opt-in only| TEL
    NUI --> WC
```

The critical invariant in this diagram: **`NotchCore` never imports `WidgetKit` or any concrete widget**, and widgets never reach into `NotchWindowController` directly — everything crosses through `EventBus`/`AppState`/`WidgetRegistry`. This is the structural fix for the coupling pattern behind NotchNook's notch-misplacement bug (widgets and geometry code entangled) and Boring Notch's leaks (widgets holding strong refs into window/controller objects that outlive their intended lifecycle).

---

## 2. Folder Structure

```
NotchPro/
├── NotchPro.xcodeproj
├── Package.swift                          # local SwiftPM packages, see below
├── NotchProApp/                           # thin app target: entry point + composition root only
│   ├── NotchProApp.swift                  # @main, builds the dependency graph, owns AppDelegate
│   ├── AppDelegate.swift                  # NSApplicationDelegate, activation policy (.accessory)
│   └── Info.plist / entitlements (non-sandboxed, no app sandbox entitlement)
│
├── Sources/
│   ├── NotchCore/                         # LOCKED module per architecture doc — engine, zero UI-feature knowledge
│   │   ├── NotchWindowController.swift    # window level/collectionBehavior; isFloatingPanel-before-level ordering bug fix lives here, with regression test
│   │   ├── NotchGeometryProvider.swift    # safeAreaInsets/auxiliaryTopLeftArea/auxiliaryTopRightArea, per-NSScreen, v1 = main screen only, v2 = all screens
│   │   ├── MediaRemoteController.swift    # MPNowPlayingInfoCenter/MPRemoteCommandCenter
│   │   ├── HotkeyManager.swift            # Carbon RegisterEventHotKey only — no CGEventTap here
│   │   ├── AppState.swift                 # @Observable cross-cutting state (geometry, active widget, display config)
│   │   ├── EventBus.swift                 # AppEvent enum + AsyncStream/Combine publisher
│   │   └── DisplayChangeObserver.swift    # NSApplication.didChangeScreenParametersNotification handling
│   │
│   ├── WidgetKit/                         # the internal plugin protocol + registry (NOT third-party-exposed, see §6)
│   │   ├── Widget.swift                   # protocol definition
│   │   ├── WidgetRegistry.swift           # static registration table, ordering, enable/disable
│   │   ├── WidgetHostView.swift           # SwiftUI container that hosts any Widget.body
│   │   └── LiveActivityProtocol.swift     # v2 stub — shared abstraction for progress/notification widgets (interface only, not implemented in v1)
│   │
│   ├── Widgets/                           # one folder per widget, each only depends on WidgetKit + NotchCore's public state, never on a sibling widget
│   │   ├── MediaWidget/
│   │   │   ├── MediaWidget.swift          # conforms to Widget
│   │   │   └── MediaWidgetViewModel.swift # @Observable, wraps NotchCore.MediaRemoteController output
│   │   ├── CalendarWidget/
│   │   │   ├── CalendarWidget.swift
│   │   │   └── CalendarProvider.swift     # EventKit read-only wrapper
│   │   ├── FileShelfWidget/
│   │   │   ├── FileShelfWidget.swift
│   │   │   └── FileShelfStore.swift       # in-memory + NSFilePromiseProvider drag/drop
│   │   ├── AIActionWidget/
│   │   │   ├── AIActionWidget.swift       # the notch-resident result card
│   │   │   └── AIActionViewModel.swift
│   │   ├── NotificationsWidget/           # v2 — folder scaffolded empty/stub now, not implemented
│   │   └── LiveActivityWidget/            # v2 — folder scaffolded empty/stub now, not implemented
│   │
│   ├── AIActionEngine/                    # separate from AIActionWidget: engine has no SwiftUI, widget has no networking
│   │   ├── AIActionEngine.swift           # orchestrates: clipboard read -> prompt template -> provider call -> publish .aiResultReady
│   │   ├── AIProvider.swift               # protocol: ClaudeProvider, OpenAIProvider conform
│   │   ├── ClaudeProvider.swift
│   │   ├── OpenAIProvider.swift
│   │   └── PromptTemplates.swift          # the fixed 4-6 v1 actions (Summarize/Explain/Fix Grammar/Translate/Explain Error)
│   │
│   ├── Licensing/
│   │   ├── LicenseManager.swift           # validate/activate/deactivate, device fingerprint
│   │   ├── LicenseKey.swift                # value type + offline-grace-period state machine
│   │   └── LicenseServerClient.swift      # REST client to Paddle/custom endpoint
│   │
│   ├── SettingsStore/
│   │   ├── SettingsStore.swift            # UserDefaults-backed @Observable, typed keys
│   │   ├── SecureSettingsStore.swift      # Keychain wrapper: license key, BYO API keys
│   │   └── SettingsMigration.swift        # versioned schema migration for UserDefaults changes across releases
│   │
│   ├── Analytics/
│   │   ├── AnalyticsClient.swift          # protocol + no-op default
│   │   ├── TelemetryDeckClient.swift      # concrete adapter, only initialized if opted in
│   │   └── AnalyticsEvent.swift           # the allowlisted event enum (closed set, reviewed in PR, see §8)
│   │
│   ├── UpdateController/
│   │   └── UpdateController.swift         # thin wrapper around Sparkle's SPUStandardUpdaterController
│   │
│   ├── SettingsUI/                        # SwiftUI, same target/pipeline as core per locked decision
│   │   ├── SettingsView.swift
│   │   ├── GeneralSettingsTab.swift
│   │   ├── AIActionsSettingsTab.swift     # API key entry, action enable/disable
│   │   ├── LicenseSettingsTab.swift
│   │   └── AboutTab.swift
│   │
│   └── PaywallUI/
│       ├── OnboardingFlow.swift
│       ├── LicenseActivationView.swift
│       └── TrialExpiredView.swift
│
├── Tests/
│   ├── NotchCoreTests/                    # NotchWindowController level-ordering regression test lives here
│   ├── WidgetKitTests/
│   ├── AIActionEngineTests/
│   └── LicensingTests/
│
├── Spikes/                                # existing — kept as the historical record of what's empirically proven
│   └── WindowLevelSpike/
│
└── docs/                                  # existing
```

**SwiftPM module graph** (local packages inside one Xcode project, not separate repos): `NotchCore` has zero dependents among widgets going the *other* direction — `WidgetKit` depends on `NotchCore`, never the reverse. `AIActionEngine` depends on `NotchCore` (for EventBus) and `Licensing`, but not on `WidgetKit` — the engine doesn't know a UI card exists, it just publishes results to the bus.

---

## 3. Module Boundaries

| Module | Owns | Explicitly NOT responsible for | Traces to |
|---|---|---|---|
| **NotchCore** | Window level/collectionBehavior lifecycle, notch geometry computation per screen, hotkey registration, MediaRemote plumbing, the `AppState`/`EventBus` primitives | Any widget's content/rendering; AI logic; settings persistence; knowing how many widgets exist or what they do | Locked module sketch. Isolating geometry+window-level here, away from feature code, is the direct fix for **NotchNook's notch-misplacement bug** — that bug class happens when geometry math gets re-derived or assumed-stale inside feature code instead of being read from one authoritative provider |
| **WidgetKit** | The `Widget` protocol, registration/ordering, the hosting view that mounts widget bodies, lifecycle (`onAppear`/`onDisappear`/teardown) | Any specific widget's business logic; must not retain widgets after they're disabled/removed | Directly engineered against **Boring Notch's memory leaks** — leaks in that codebase trace to widget-ish view models retained by the wrong owner past their lifecycle. `WidgetRegistry` owns widget lifetime explicitly and weakly references inactive widgets |
| **Widgets/* (Media/Calendar/FileShelf/AIAction)** | Their own view + view model only | Each other. MediaWidget must not know FileShelfWidget exists; no cross-widget singletons | MVP scope explicitly enumerates 4 independent widgets — keeping them mutually unaware is what lets v2's Notifications/LiveActivity widgets be added later "without NotchCore needing to know about each one specifically" |
| **AIActionEngine** | Clipboard capture, prompt construction, provider HTTP calls, publishing the result event | Rendering the result (that's `AIActionWidget`'s job); deciding whether the user is licensed (that's `LicenseManager`'s job, engine just asks it) | MVP scope: "bring-your-own-API-key... not a hosted backend." Separating engine from widget is what makes v2's "model choice, custom prompts" extension additive, not a rewrite |
| **Licensing** | Key format/validation, device binding, offline grace period, gating decision (`isAIActionsUnlocked: Bool`) | Payment processing/checkout UI (delegate to Paddle's hosted checkout); does not store the *price* the user paid — only entitlement state | Avoids the **NotchNook "price changed, no compensation for early buyers" trust failure** — see §9 |
| **SettingsStore** | All non-secret user prefs (UserDefaults), schema versioning/migration | Secrets (delegates to `SecureSettingsStore`/Keychain); does not gate features itself — only `LicenseManager` gates | Keeps a hard line between "preference" and "entitlement" so a UserDefaults reset/sync glitch can never accidentally unlock or lock paid features |
| **Analytics** | Opt-in state, the closed allowlist of events, batching/sending to the chosen vendor | Collecting anything not on the allowlist; no automatic IP/device fingerprinting beyond what TelemetryDeck's privacy-preserving hashing already does | No App Store analytics (locked distribution decision) forces a custom choice — see §8 |
| **UpdateController** | Wrapping Sparkle's updater controller, exposing "check now"/"auto-check" toggle to Settings | Hosting the appcast (that's CDN/infra, not app code); does not implement its own update mechanism | Direct enabler of the 48-hour beta-patch commitment — see §10 |
| **SettingsUI / PaywallUI** | Presentation only | Any business logic — every view model they touch lives in the module that owns that domain (`LicenseManager`, `SettingsStore`, `AIActionEngine`) | Locked module sketch: "same codebase, same pipeline as core," but presentation-only keeps it from becoming a dumping ground |

---

## 4. State Management

**Pattern: one cross-cutting `AppState` (`@Observable`) + one `@Observable` view model per widget. No global singleton soup, no third-party state library.**

```swift
// Sources/NotchCore/AppState.swift
@Observable
final class AppState {
    private(set) var notchGeometry: NotchGeometry        // derived, recomputed on display-change events
    private(set) var hudPresentation: HUDPresentation     // .pill / .expanded(WidgetID) — the ONE place "what's currently shown" lives
    private(set) var activeDisplay: NSScreen.DisplayID    // v1: always main; v2: tracked per-screen
    private(set) var isLicensed: Bool                     // mirrors LicenseManager, read-only here

    // Mutated only by NotchCore internals (WindowController, GeometryProvider) and EventBus handlers.
    // Widgets read this; they never write it directly.
}
```

- **Lives in `NotchCore`** — it's the only state every other module needs to read (geometry to size itself, `hudPresentation` to know if it's the currently-expanded widget, `isLicensed` to know whether to show a paywall nudge).
- **Derived vs. stored**: `notchGeometry` is *recomputed*, not cached-and-trusted, on every `NSApplication.didChangeScreenParametersNotification` — this is a direct guard against NotchNook-style misplacement after sleep/wake or display reconfiguration, where stale cached geometry is the usual root cause.
- **Per-widget state is local**, not hoisted into `AppState`: `MediaWidgetViewModel`, `CalendarWidgetViewModel`, etc. are `@Observable` and own their own widget-specific data (now-playing track, next meeting, shelf contents). They read `AppState` for things like "am I the expanded widget" but never write into it, and `AppState` never knows a `MediaWidgetViewModel` exists.
- **Rule of thumb codified in code review**: if a piece of state is needed by more than one widget or by `NotchCore` itself, it goes in `AppState`. If it's needed by exactly one widget, it stays in that widget's own view model. This single rule is what prevents the "everything ends up in one God object" drift that compounds into Boring Notch-style entanglement over multiple feature releases.
- `SettingsStore`, `LicenseManager` are separate `@Observable` objects, not folded into `AppState` — they're injected into the views/engines that need them (`SettingsUI`, `AIActionEngine`) via the composition root in `NotchProApp.swift`, not read globally. This keeps `AppState` scoped to "what's on screen right now," not "all app state everywhere."

---

## 5. Event System

**A single `EventBus` carrying a closed `AppEvent` enum, built on `AsyncStream` (continuation-based), consumed via `for await`.** Chosen over raw Combine `PassthroughSubject` for two reasons: structured concurrency fits Swift 6 strict-concurrency checking better for a long-lived background process, and `AsyncStream`'s buffering policy gives explicit backpressure control — relevant because hotkey presses and display-change notifications are bursty.

```swift
// Sources/NotchCore/EventBus.swift
enum AppEvent: Sendable {
    case hotkeyPressed(HotkeyID)
    case nowPlayingChanged(NowPlayingInfo)
    case displayConfigChanged
    case aiActionRequested(actionID: AIActionID, clipboardSnapshot: String)
    case aiResultReady(actionID: AIActionID, result: Result<String, AIActionError>)
    case fileDropped(FileShelfItem)
    case licenseStateChanged(LicenseState)
    // v2, added without touching v1 cases or any v1 subscriber:
    // case notificationReceived(NotificationPayload)
    // case liveActivityUpdated(LiveActivityID, LiveActivityState)
}

final class EventBus {
    static let shared = EventBus()
    private var continuations: [UUID: AsyncStream<AppEvent>.Continuation] = [:]

    func publish(_ event: AppEvent) { /* fan out to all continuations */ }
    func subscribe() -> AsyncStream<AppEvent> { /* new continuation, returned to caller */ }
}
```

**Flow for the MVP's signature feature** (hotkey → AI → notch card):
1. `HotkeyManager` fires `Carbon RegisterEventHotKey` callback → publishes `.hotkeyPressed(.aiSummarize)`.
2. `AIActionEngine` subscribes, filters for `aiAction*` hotkey IDs, checks `LicenseManager.isAIActionsUnlocked` — if false, publishes `.licenseStateChanged` data the Settings/Paywall UI reacts to instead of calling the AI provider.
3. If licensed: reads clipboard, builds prompt, calls provider, publishes `.aiResultReady`.
4. `AppState` (or directly `AIActionWidget`'s view model, subscribed independently) reacts, sets `hudPresentation = .expanded(.aiAction)`.
5. `NotchUI` observes `AppState.hudPresentation` change, animates the card open.

**Why this design doesn't need a rewrite for v2**: the bus is keyed on an open-ended enum and a pub/sub fanout model, not a tightly-typed single-purpose pipeline. v2's notifications HUD adds `.notificationReceived` cases and a `NotificationsWidget` subscriber — zero changes to `HotkeyManager`, `AIActionEngine`, or any v1 widget. The same applies to live-activity progress: a `.liveActivityUpdated` case plus the `LiveActivityProtocol` stub already scaffolded in `WidgetKit/` is the full extension surface. The bus itself never needs new infrastructure, only new enum cases and new subscribers — this is the concrete mechanism behind the "shared infrastructure before features that need it" sequencing logic in the product strategy doc.

---

## 6. Plugin/Widget System

```swift
// Sources/WidgetKit/Widget.swift
protocol Widget: Identifiable {
    var id: WidgetID { get }
    var preferredOrder: Int { get }              // shelf ordering, user-overridable in Settings
    var supportsExpandedPresentation: Bool { get } // can it become the "island" card, or pill-only?

    @ViewBuilder func pillContent(state: AppState) -> AnyView      // collapsed/glanceable view
    @ViewBuilder func expandedContent(state: AppState) -> AnyView  // the "island" card

    func activate()    // called once on registration — subscribe to EventBus here
    func deactivate()  // called on disable — MUST cancel subscriptions, this is the leak-prevention contract
}
```

```swift
// Sources/WidgetKit/WidgetRegistry.swift
final class WidgetRegistry {
    static let shared = WidgetRegistry()
    private(set) var widgets: [any Widget] = []   // populated at app launch from the composition root, NOT self-discovered

    func register(_ widget: any Widget) {
        widgets.append(widget)
        widget.activate()
    }
    func unregister(_ id: WidgetID) {
        guard let w = widgets.first(where: { $0.id == id }) else { return }
        w.deactivate()
        widgets.removeAll { $0.id == id }
    }
}
```

Registration happens explicitly in `NotchProApp.swift`'s composition root (`WidgetRegistry.shared.register(MediaWidget()); .register(CalendarWidget()); ...`), not via reflection/auto-discovery — deliberate, because auto-discovery is exactly the kind of "magic" that makes leak-tracing hard in a category where memory leaks (Boring Notch) are a documented, named failure mode. Every widget's lifetime is explicit and traceable to one line of code.

**`deactivate()` is the leak-prevention contract**: code review for any new widget must verify `deactivate()` tears down every `EventBus` subscription and every Combine/AsyncStream task it started in `activate()`. This is enforced by a `WidgetKitTests` lifecycle test that registers, deactivates, and asserts zero retained continuations — a regression guard specifically aimed at Boring Notch's documented bug class.

**Third-party plugin exposure: internal-only for v1/v2, explicitly not yet for v3 consideration, for three concrete reasons:**
1. **Security/sandbox posture** — the app is non-sandboxed by locked decision. A third-party plugin API in a non-sandboxed host is a meaningfully larger attack surface (arbitrary code with the same Carbon-hotkey/Accessibility-adjacent privileges as the host) than first-party widgets reviewed in-house. Shipping that safely needs its own sandboxing/entitlement design that doesn't exist today.
2. **API stability cost** — `Widget` protocol is expected to change shape across v1→v2 (the `LiveActivityProtocol` stub is evidence it's still settling). Committing to a public, versioned plugin ABI now would freeze a protocol that isn't done evolving, directly repeating the trap of shipping a public API before the design is proven — the same "grew scope before stability" pattern documented for NotchNook/Boring Notch/Alcove, just applied to an API surface instead of a feature surface.
3. **No product signal yet that a plugin ecosystem is wanted** — none of the 21 competitors analyzed have a third-party plugin system; this would be venturing into genuinely unproven territory for the category with zero demand evidence, which fails the same "must map to demonstrated demand" bar the MVP scope doc applies everywhere else.

If a public plugin SDK is ever built (V3+), this internal protocol is the design to harden, version, and sandbox — not a separate system bolted on later. That's why it is a clean `protocol` with `AnyView`-erased rendering today, rather than something tied to internal types: the shape is already plugin-shaped, just not plugin-*exposed*.

---

## 7. Settings System

**Persistence: UserDefaults for preferences, Keychain for secrets, file-based only for the (rare) case of structured data too large/complex for either.**

| Data | Store | Why |
|---|---|---|
| Widget enable/disable, ordering, hotkey bindings, "launch at login," theme | `UserDefaults` via `SettingsStore` | Small, scalar/Codable-struct values; native `@AppStorage`/`UserDefaults.didChangeNotification` integration is the path of least resistance and is what every comparable utility (Bartender, Ice) uses |
| User's Claude/OpenAI API key | **Keychain**, via `SecureSettingsStore`, never `UserDefaults` | API keys are secrets; UserDefaults (a plist on disk) is not an acceptable place for them regardless of sandbox status — this is a hard rule, not a judgment call |
| License key + device-binding token | **Keychain** | Same reasoning — also makes the key survive an app reinstall (Keychain items default to surviving uninstall), reducing "lost my license key" support burden, a documented pain point in this category |
| File shelf contents (v1: ephemeral, not persisted across relaunch) | None — in-memory only | MVP scope says "minimal version," no cloud sync, no persistence requirement; keeping it in-memory avoids inventing a file format that v2 would have to migrate |
| Settings schema version | `UserDefaults["settingsSchemaVersion"]` read by `SettingsMigration` | One key, checked once at launch, runs forward migrations only |

**Interaction with licensing**: `SettingsStore` and `LicenseManager` are peers, not parent/child. `AIActionsSettingsTab` reads `LicenseManager.isAIActionsUnlocked` directly to decide whether to render the API-key entry fields as active or as a "Unlock AI Actions" paywall nudge — `SettingsStore` itself holds no licensing logic and cannot be tricked into unlocking a feature by editing a plist (a real, if low-effort, attack a naive "store an `isPro: Bool` in UserDefaults" design invites). The actual gate check happens inside `AIActionEngine` before any provider call is made, not just in the UI layer — UI-only gating is bypassable by anyone who can read Swift source/SwiftUI body code with a debugger, so the engine enforces it independently of what Settings displays.

---

## 8. Analytics System

**Recommendation: TelemetryDeck for product analytics (opt-in, anonymous, aggregate-only), Sentry for crash reporting (opt-in, separate toggle), nothing by default.**

Why these two, concretely:
- **No App Store analytics is available** (locked distribution decision) — App Store Connect's free crash/usage dashboards simply don't exist for a Developer-ID-distributed app, so *something* has to fill that gap or the team is flying blind on stability, which is precisely the blind spot that let NotchNook's battery-drain bug go unresolved for 2+ years (no telemetry to even quantify it) and let Alcove's crash backlog grow unbounded before the repo went dark.
- **TelemetryDeck** specifically: built for indie/small-team macOS and iOS apps, anonymous by design (salted, rotating, non-reversible identifiers — no device fingerprinting, no IP storage), EU-hosted with a clear privacy posture, and cheap at this app's expected scale. This matters because **the audience for this app is unusually telemetry-sensitive** — it's a paid utility that runs with elevated-feeling privileges (global hotkeys, clipboard access, non-sandboxed), and this exact user base (developers, power users) is the demographic most likely to inspect network traffic and write a scathing review over silent telemetry. An opt-in, named-on-first-launch, named-in-Settings telemetry system is a trust feature here, not just a compliance checkbox.
- **Sentry** for crash reporting specifically (not folded into TelemetryDeck) because stack-trace-level crash data is more sensitive than aggregate usage counts and deserves its own explicit opt-in toggle, plus Sentry's macOS crash symbolication tooling is mature and exactly suited to catching the Boring-Notch-style "crash 3 seconds after window show" class of bug in the wild, with full stack traces, before App Store-less invisibility lets it go unnoticed like it did for competitors.

**What gets measured (the closed allowlist, enforced by `AnalyticsEvent` being a closed enum, not a free-form string-key API):**
- App launch, app version, macOS version (for beta-compatibility triage — directly supports the 48-hour commitment by telling the team which OS versions are actually in the field)
- Widget enabled/disabled (aggregate counts only — which widgets matter, not which files were dragged or what calendar events say)
- AI Quick Action invoked (action type + provider, **never clipboard content, never AI response content**)
- Crash reports (Sentry, separate opt-in)
- License activation success/failure (aggregate, no key value, no email)

**What is explicitly never collected, by architecture not just policy**: clipboard contents, AI prompts/responses, calendar event details, file names/paths from the file shelf, API keys. `AnalyticsEvent`'s closed enum cases physically cannot carry these — there's no `String` payload field that could accidentally leak them, by construction.

**Onboarding flow**: opt-in toggle is shown once, during `PaywallUI/OnboardingFlow.swift`, defaulting to **off**, with a one-line explanation and a Settings path to change it later. No telemetry call fires before this screen is dismissed.

---

## 9. Licensing System

**Design: server-issued license keys, format-validated offline, activation-validated online against a small REST endpoint, device-bound with an offline grace period, entitlement-only (no payment logic in the app).**

### Mechanics
1. **Purchase**: handled entirely outside the app — Paddle Checkout (or Gumroad) as the merchant of record. This keeps PCI/tax-compliance burden off the app entirely, consistent with "not StoreKit" but also "not reinventing payments."
2. **Key issuance**: Paddle/Gumroad webhook → a small backend service generates a license key (`NPRO-XXXX-XXXX-XXXX-XXXX`, checksum-validated format so obviously-fake keys reject offline with zero network call) and emails it to the buyer.
3. **Activation**: `LicenseServerClient.activate(key:deviceID:)` — `deviceID` is a stable, non-PII hardware identifier (e.g., a hash derived from `IOPlatformUUID`, not a MAC address or anything user-identifying). Server records `(key, deviceID, activatedAt)` and returns a signed activation token.
4. **Device binding**: the product strategy doesn't specify a device count, but the category norm (NotchNook: 5 devices; DynamicLake: 3) suggests **3 devices per key** as the default, configurable server-side without an app update (the limit lives server-side, not hardcoded client-side) — `LicenseManager` just receives "activations remaining" from the server response and renders it.
5. **Local validation**: the signed token is cached in Keychain (`SecureSettingsStore`). On launch, `LicenseManager` checks the token's signature and expiry locally first (fast, offline, no network dependency for the common case) — this is the **zero/near-zero idle CPU and no-polling architectural constraint applied to licensing too**: no periodic "phone home" timer, only re-validate on app launch and on explicit user action (e.g., "Deactivate this device").
6. **Offline grace period**: if local validation succeeds but a fresh server check fails (network down) or simply isn't attempted, the app stays fully functional for **14 days** from the last successful validation timestamp (stored alongside the token). Past 14 days with no successful re-validation, `AIActionEngine`'s gate (not the whole app — see below) soft-locks with a clear "reconnect to verify your license" message, not a hard app crash/lockout. This specifically avoids the "app stops working because you were on a plane" complaint pattern that erodes trust as badly as a pricing complaint.

### What exactly gets gated
**Only `AIActionEngine`'s provider call is gated** — per the product strategy, AI Quick Actions is "the revenue lever," and HUD core/media/calendar/file-shelf are retention/parity features that should never be held hostage by a license check (a license-server outage must never break the notch itself, which would be a far worse trust failure than a feature paywall). Concretely: `AIActionEngine.handle(_ event: .aiActionRequested)` checks `LicenseManager.isAIActionsUnlocked` as its first line; if false, it publishes `.aiResultReady(.failure(.licenseRequired))` and the widget renders the paywall nudge in the card instead of a result. Every other widget never calls `LicenseManager` at all.

A free trial (the category norm — Seam does "48h trial + 14-day refund") is implemented as the same offline-grace-period state machine seeded with a synthetic "trial" token generated locally at first launch (no server round-trip needed to start a trial), expiring after a fixed window — reusing the grace-period machinery rather than building a second one.

### Avoiding NotchNook's documented trust failure
NotchNook's complaint pattern was **price changes with no compensation path for earlier purchasers** — buyers who paid full price felt punished when pricing/tiers shifted later with no grandfathering. The architectural answer: **`LicenseKey` entitlements are versioned and additive, never silently downgraded.** Concretely:
- The server-side license record stores `tier: String` (e.g., `"v1-lifetime"`) at time of purchase, and `LicenseManager` checks "does my tier satisfy this feature's minimum tier" rather than "do I have *the current* license" — so if pricing/packaging changes in v2 (e.g., introducing a metered hosted AI tier per the v2 roadmap), an existing `v1-lifetime` key is contractually defined to keep unlocking everything it unlocked on the day it was purchased, by construction, not by a support-ticket-driven manual exception.
- This is a one-line policy decision with real teeth specifically because the *code* enforces it structurally (tier-comparison, not key-equality) — making "grandfather existing buyers" the default behavior of the system rather than a future engineering ask the team has to remember to honor under pricing pressure.

---

## 10. Update System

**Recommendation: Sparkle (sparkle-project.org), the de facto standard for Developer-ID-signed, non-MAS macOS apps — used by exactly this category's comparable tools (most Setapp/direct-distribution utilities) and explicitly designed for the EdDSA-signed-appcast model this distribution path requires.**

### Why Sparkle, concretely (not generically)
- It is **the only mature, audited option** for this exact distribution shape (non-sandboxed, Developer ID, direct download) — building a custom updater is pure unjustifiable risk for a security-sensitive code-delivery path when a de facto standard already exists and is used by the entire adjacent-category precedent set (Bartender, CleanShot X, Ice — all cited in the tech-stack decision doc as comparable apps).
- EdDSA-signed appcasts mean update payloads are cryptographically verified before install — required given the app already runs with elevated-feeling privileges (global hotkeys); an unsigned/weakly-verified update channel would be a worse security hole than anything sandboxing would have prevented.
- Supports silent background download + user-confirmed install, fitting the "near-zero idle CPU" constraint: Sparkle's own background check is a low-frequency timer (configurable interval, default 24h), not a poll loop — compatible with the zero-polling architectural principle in spirit (infrequent scheduled check, not continuous).

### Operational mechanics supporting the 48-hour beta-compatibility commitment
1. **Two appcast channels**: `appcast.xml` (stable) and `appcast-beta.xml` (beta-track opt-in, surfaced as a Settings toggle "Get pre-release updates" — lets the small subset of users running macOS betas self-select into faster, less-tested builds without affecting the stable cohort).
2. **CI pipeline**: the moment Apple ships a macOS beta, a dedicated `beta-compat` CI lane runs the existing test suite against the new SDK/simulator image (GitHub Actions macOS runner pinned to the beta Xcode); failures triage immediately, fix branches get expedited review.
3. **The 48-hour commitment is operational, not architectural** (per the product strategy doc, "this is not a code feature... it must be operational from day one") — but the *update system* is what makes a 48-hour fix turnaround actually reach users fast: Sparkle's beta channel + a pre-staged `appcast-beta.xml` update means a hotfix can go from merged PR to installed-on-beta-users'-machines same-day, not gated behind App Store review (which the locked distribution decision already ruled out, but it's worth naming explicitly: this is the concrete payoff of that earlier decision for this specific commitment).
4. **Update telemetry** (opt-in, via the Analytics allowlist in §8): "update check succeeded/failed," "update installed, version X→Y" — lets the team see in aggregate whether a beta-compat fix has actually reached the field, closing the loop on the commitment rather than just hoping it shipped.

---

## Summary of Decisions Traced to Constraints

| Decision | Traces to |
|---|---|
| `NotchCore` knows nothing about widgets; `Widget` protocol + registry | Boring Notch memory leaks, NotchNook notch misplacement |
| Geometry recomputed on display-change, never cached-trusted | NotchNook/Alcove misplacement-after-sleep/external-display bugs |
| `EventBus` as open enum + pub/sub, not point-to-point | V2 notifications/live-activity must plug in "without a rewrite" (explicit requirement) |
| Internal-only `Widget` protocol, no public plugin SDK yet | Non-sandboxed security surface + unstable protocol shape + zero category precedent |
| AI gating lives in the engine, not just the UI | Prevents trivial bypass; UI-only gating is not a real gate |
| Tier-based (not key-equality) entitlement checks | NotchNook's no-compensation-for-early-buyers trust failure |
| 14-day offline grace period, soft-lock only on AI feature | Avoids "app stops working" trust failure; never blocks core HUD |
| Sparkle + dual appcast channels | 48-hour beta-compatibility commitment; non-MAS distribution (locked) |
| TelemetryDeck + Sentry, opt-in, closed event allowlist | No App Store analytics (locked distribution); telemetry-sensitive audience |
| No polling anywhere (hotkeys, geometry, license, updates all event/interval-driven, not loop-driven) | Zero/near-zero idle CPU (locked MVP constraint) |

## Sources

- `Spikes/WindowLevelSpike/Sources/WindowLevelSpike/AppDelegate.swift`
- `docs/architecture/tech-stack-decision.md`
- `docs/strategy/product-strategy.md`
- `docs/research/competitor-analysis.md`
- `docs/research/user-personas.md`
