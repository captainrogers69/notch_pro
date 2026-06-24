# Notch Pro — Production Readiness

*Builds on `docs/architecture/tech-stack-decision.md` (pure native, locked), `docs/strategy/product-strategy.md` (MVP/V2/V3, locked), `docs/architecture/system-architecture.md` (module boundaries, Sentry+TelemetryDeck analytics, licensing, update system, all locked), `docs/research/competitor-analysis.md`, and the verified spike at `Spikes/WindowLevelSpike/Sources/WindowLevelSpike/AppDelegate.swift`. Every recommendation below traces to a locked constraint, an MVP scope line, or a named competitor failure (NotchNook, Boring Notch, Alcove). Confidence-tagged where research carries real uncertainty; decisive everywhere else.*

---

## 1. Error Handling

**Policy: every user-facing failure gets one of three treatments — notch-card inline error state (AI/in-flow features), a persistent but dismissible Settings banner (background/infrastructure failures), or silent log-only (cosmetic/recoverable). Nothing fails silently if it blocks something the user explicitly asked for.** The rule for which bucket a failure falls into: **if the user just took an action and is waiting on a result, the failure surfaces in the card that would have shown the result — never a modal, never a notification.** This is consistent with the existing design for the license-gate failure (`.aiResultReady(.failure(.licenseRequired))` rendered in the card itself) — the pattern generalizes to every other `AIActionEngine` failure mode rather than inventing a new UI surface per error type.

| Failure | User sees | Logged | Retry/recovery |
|---|---|---|---|
| AI provider: rate limit (429) | Card shows "Rate limited — try again in a moment" with a manual retry button. No auto-retry loop (would violate near-zero-idle-CPU/no-polling principle). | `os_log` `.default`, category `aiActionEngine`: action ID, provider, HTTP status, retry-after header value if present. Never the prompt/response body. | Manual retry only; one-shot, no backoff timer running in background. |
| AI provider: network unreachable | Card shows "Couldn't reach \(provider) — check your connection," manual retry. | `.default`, category `aiActionEngine`: `URLError` code, provider, action ID. | Manual retry. |
| AI provider: bad/revoked key (401/403) | Card shows "API key rejected — check it in Settings → AI Actions," with a direct link into `AIActionsSettingsTab`. | `.default`, category `aiActionEngine`: provider, HTTP status. **Never the key itself, not even truncated/hashed**, per §5. | No retry until key is changed; engine does not keep attempting with a known-bad key. |
| License server unreachable | **No modal, no interruption.** Inside the 14-day offline grace period (already locked): app behaves exactly as if licensed, zero visible change. After grace expires: AI card shows the existing "reconnect to verify your license" soft-lock message — this just confirms it's a card-level message, not a blocking dialog. A **Settings banner** ("Last verified 11 days ago — reconnect soon") appears starting at day 10, so the soft-lock is never a surprise. | `.info`, category `licensing`: last-successful-validation timestamp, days remaining, HTTP status of failed attempt (no key/token value). | Automatic retry only on next app launch or explicit "Verify Now" button — no background polling, consistent with the locked no-polling licensing design. |
| EventKit/Calendar permission denied | `CalendarWidget` renders a permanent, non-nagging empty state inside its own pill/card: "Calendar access not granted — Open System Settings," one tap deep-links to the Privacy & Security calendar pane. **Never a recurring system permission re-prompt** (macOS only allows one programmatic prompt per app per permission lifetime anyway). | `.info`, category `calendarWidget`, once per state transition (granted→denied, denied→granted), not once per render. | No retry loop; state is read via `EKEventStore.authorizationStatus(for: .event)` only on launch and on `NSApplication.didBecomeActiveNotification`, not polled. |
| Clipboard read fails (empty/non-text clipboard, or macOS 16+ pasteboard-access prompt denied — see §6) | Card shows "Nothing to act on — copy some text first" if clipboard is empty/non-text. If the **user denied pasteboard access** (macOS 16+, see Privacy section): card shows "Notch Pro needs clipboard access for this — enable in System Settings," with deep link. | `.info`, category `aiActionEngine`: which case (empty/non-text/denied), **never clipboard content**. | No retry; user must act (copy text, or grant permission) and re-press the hotkey. |
| Carbon hotkey registration fails (conflict with another app) | A **Settings banner** in `GeneralSettingsTab`/`AIActionsSettingsTab` ("⌥⌘S is already in use by another app — choose a different shortcut"), shown at the point of assignment, not discovered later via a failed silent hotkey press. | `.error`, category `hotkeyManager`: requested combo, Carbon error code (e.g. `eventHotKeyExistsErr`). | No auto-fallback to a different combo (silently changing a user's chosen shortcut is worse than telling them it failed) — user must pick another binding in Settings. |
| Sparkle update download fails | Settings → General shows "Update failed to download — will retry on next check" (non-blocking banner, auto-clears on next successful check). | `.error`, category `updateController`: Sparkle error domain/code, appcast channel (stable/beta). | Sparkle's existing interval-based recheck (default 24h) is the retry; no separate retry timer added. |

**Cross-cutting rule**: `AIActionEngine`, `LicenseManager`, and `CalendarProvider` all publish failures through the existing `EventBus`/`AppEvent` enum (extending `AIActionError` to cover rate-limit/network/auth/clipboard-denied distinctly, rather than a single generic `.failed` case) — error *handling* stays in the same architectural lane as the success path, with widgets pattern-matching on the specific case to render the right inline message.

---

## 2. Crash Reporting (Deepened)

### 2.1 Highest-risk scenarios, ranked

| Rank | Scenario | Why it's the top risk |
|---|---|---|
| 1 | **`NotchWindowController` window-level/`collectionBehavior` lifecycle** — display sleep/wake, external display attach/detach while the panel is showing, Space switches, fullscreen-app transitions | This is the *documented* fragility class (the spike already found and fixed one real bug: `isFloatingPanel = true` resets `.level`). Fullscreen-overlay and multi-display behavior are **not yet proven**. Community reports cite `.screenSaver`-level panels crashing ~3s after window show under `canBecomeKey`/`canBecomeMain` overrides. |
| 2 | **`DisplayChangeObserver`/`NotchGeometryProvider` recomputation** on `didChangeScreenParametersNotification` | Runs on every sleep/wake and monitor plug/unplug — high *frequency* on a path touching optional `NSRect?` unwrapping (`auxiliaryTopLeftArea`/`auxiliaryTopRightArea` confirmed nil on non-notched displays). |
| 3 | **`AIActionEngine` provider HTTP layer** under malformed/oversized responses, especially clipboard payloads larger/stranger than fixed-action templates expect | Untrusted-input-shaped surface that's new in v1 with no competitor precedent to learn from. |
| 4 | **Sparkle update install step** | Lower frequency but highest blast radius if it corrupts an install — Sparkle is mature/audited so lower probability, not zero. |
| 5 | **`WidgetRegistry` lifecycle** under rapid enable/disable in Settings | Lower crash risk than leak risk (Boring Notch's failure mode is leaks, not crashes) — but double-`deactivate()` or use-after-deactivate is a plausible crash. |

**Implication for Sentry configuration**: enable AppKit lifecycle breadcrumbs explicitly (window-level changes, screen-parameter notifications) — add `SentrySDK.addBreadcrumb` calls at `NotchWindowController`'s level-set/collectionBehavior-set points and in `DisplayChangeObserver`'s notification handler, not just relying on default OS breadcrumbs, because the crash-causing *sequence* (which property set in which order) is precisely what's fragile here.

### 2.2 Symbolication pipeline for a non-MAS, Developer-ID-distributed app

Confirmed (High confidence): dSYM upload is standard, solved tooling regardless of distribution channel — not MAS-specific. Concrete pipeline:

1. `DEBUG_INFORMATION_FORMAT = dwarf-with-dsym` for Release configuration, explicitly verified in CI.
2. CI step immediately after archive/notarize, before upload to the Sparkle appcast: `sentry-cli debug-files upload --include-sources` (the flag matters because Notch Pro is closed-source — without it, stack traces lack source context needed for the window-level bug class).
3. **Build-failure gate**: if dSYM upload fails, fail the CI build — do not proceed to notarization/distribution. Recovering dSYMs after the fact for a Developer-ID build (no App Store Connect copy to re-derive from) is harder than for MAS, so this is a release blocker, not a warning.
4. Archive dSYMs in CI artifacts (not just Sentry's copy) for at least the release's appcast lifetime — no MAS-side mirror exists to recover from.

### 2.3 Crash-free session rate ship-gate

**Research finding (Medium-High confidence, Sentry/Instabug industry data)**: 99.5%+ crash-free sessions is the modern consumer-app baseline; 99.95%+ is competitive/top-tier; below 99% is an active stability problem.

**Decisive v1 ship-gate: 99.5% crash-free sessions minimum to leave beta, 99.0% hard floor blocks any release.** Not the more aggressive 99.95% tier — v1 is shipping the category's highest-documented-fragility code path on an architecture that explicitly hasn't validated fullscreen-overlay/multi-display in production; setting a top-tier bar for deliberately-unvalidated territory would be performative precision. Revisit upward toward 99.9%+ once v2's dedicated multi-display spike is complete with its own field data.

**Process attached to the number**: computed per release, gates promotion from beta-appcast to stable-appcast — a release that doesn't clear 99.5% among its beta cohort within 72 hours does not promote to stable, regardless of calendar pressure. This operationalizes the 48-hour beta-compatibility commitment: fast turnaround only earns trust if paired with not shipping something less stable than what it replaced.

---

## 3. Telemetry (Deepened)

The allowlist itself is locked. What's missing is the **operational layer that turns those events into something a small team actually watches**, designed to catch (a) missed macOS-beta incompatibility inside the 48-hour window, and (b) a slow-burn resource-drain bug going unnoticed for years (NotchNook's documented failure).

### 3.1 Dashboards required at v1 launch

| Dashboard | Metric | Cadence | Why it exists |
|---|---|---|---|
| macOS version distribution | App launches segmented by macOS version | Real-time/daily | Direct input to the 48-hour commitment — see the moment a meaningful population hits a new beta, don't infer it. |
| Crash-free rate by release + macOS version | Sentry release health, cross-tabbed | Real-time | A release can be 99.6% crash-free in aggregate while 90% crash-free specifically on a new beta — aggregate-only hides exactly the signal the commitment depends on. |
| Widget enable/disable rates | Already-allowlisted, aggregated | Daily | A counter nobody looks at isn't telemetry, it's a database. |
| AI action invocation + success/failure split by error case | Action type + provider (locked) + failure case (new, still non-content) | Daily | Distinguishes "AI feature unused" from "AI feature used but broken" — invisible if only invocation counts are tracked. |

### 3.2 The NotchNook early-warning metric

**What would have caught NotchNook's battery-drain bug in week 1 instead of year 2: a session-level idle-resource-delta signal, not raw CPU/RAM telemetry.** NotchNook's failure wasn't lack of *any* telemetry — nobody had any quantified signal at all. Collecting continuous CPU%/RAM would itself look like surveillance to a privacy-sensitive audience. The right signal is a **single derived event, not a stream**:

- **New allowlisted event: `sessionResourceAnomaly(severity: .moderate | .severe)`** — fired at most once per session, client-computed, only if idle CPU or RAM exceeds a hardcoded multiple of its own expected baseline (e.g., idle CPU >5% sustained >2 min while no widget is active, or RSS >2x the ~70MB target sustained for the session). Carries zero information about *what* the user was doing — just "this session's resource profile was anomalous."
- **Why this beats waiting for reviews/forum complaints**: complaint-based discovery has a reporting-bias floor — only users who notice, attribute it correctly, and bother to post ever surface it, and even then as an unquantified anecdote. A derived anomaly event gives a *rate* in days, not years.
- **Alert threshold set at launch**: if `sessionResourceAnomaly` rate exceeds **2% of sessions** in any 24h rolling window following a release, that release gets the same severity-of-response as the crash-free gate. This ties the locked zero-idle-CPU constraint to an actual tripwire instead of an unmonitored aspiration.

This is one new closed-enum case, zero free-form payload — fully consistent with the existing "closed enum, no String payload that could leak" design.

---

## 4. Logging

**Strategy: `os_log`/`Logger`, one subsystem (`com.notchpro.app`), one category per module, level discipline enforced structurally, not just by convention.**

| Category | Module | `.debug` | `.info`/`.default` | `.error`/`.fault` |
|---|---|---|---|---|
| `notchWindowController` | NotchCore | Level/collectionBehavior set sequence (the §2.1 breadcrumb trail) | Display attach/detach, Space switch | Level-set ordering violated (defensive assertion) |
| `notchGeometry` | NotchCore | Computed rects per screen, aux-area nil-ness | Display config changed | Degenerate rect (zero/negative width) |
| `hotkeyManager` | NotchCore | Registration attempts | Successful registration | Registration failure + error code |
| `aiActionEngine` | AIActionEngine | **Nothing about clipboard/AI content, ever, at any level** | Action invoked (ID, provider, not content), gate check result | Provider HTTP error class, status + provider only |
| `licensing` | Licensing | Token expiry checks | Activation/deactivation success | Validation failures (no key/token value) |
| `calendarWidget` | Widgets | — | Authorization transitions | EventKit query errors (no event details) |
| `widgetRegistry` | WidgetKit | Register/unregister + widget ID | — | Double-deactivate / use-after-deactivate |
| `updateController` | UpdateController | Appcast check timing | Check succeeded, version found | Download/install failure + code |
| `analyticsClient` | Analytics | Event about to fire (case name only) | Opt-in state changes | Send failure (network-level only) |

### 4.1 What must NEVER be logged, enforced structurally

**Clipboard content and AI provider responses are the single highest-sensitivity data this app touches** — clipboard routinely contains passwords, API keys, unreleased code, PII (this audience pastes real work content multiple times a day). Policy:

- **Never logged at any level, including `.debug`** — unified-log `.debug` is still retrievable via Console.app/`log show` or a sysdiagnose bundle, so "debug-only" isn't actually safe. Debug builds needing clipboard inspection use a separate, manually-enabled `#if DEBUG print()`, never `os_log`, never the shared pipeline.
- **Enforced by type, not just code review**: types carrying clipboard content must not conform to `CustomStringConvertible`/`CustomDebugStringConvertible` with content in the description; logging call sites pass only `actionID`, `provider`, and the `Result` *case*, never the associated content value — mirroring the closed-enum discipline already applied to `AnalyticsEvent`.
- **Sentry breadcrumbs/error context scrubbed identically** — register a `beforeSend`/`beforeBreadcrumb` hook that drops/redacts any `aiActionEngine`-tagged breadcrumb not already restricted to (actionID, provider, error-case). An opted-in crash reporter must never become the channel clipboard content round-trips through to a third party.
- **Calendar event titles/details**: same treatment — log authorization transitions and query *errors* only, never titles/attendees/locations.

### 4.2 Retention/rotation

OS-level unified-logging rotation applies; Notch Pro does **not** implement a custom log file/rotation system — that would mean writing a second, app-controlled copy of potentially sensitive data to disk, strictly worse for the §4.1 guarantee than relying on Apple's managed store. Exception: Sentry's local pre-upload crash cache follows the SDK's own default retention.

---

## 5. Security

### 5.1 Keychain access control

| Secret | Access control | Why |
|---|---|---|
| BYO API key (Claude/OpenAI) | `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` | Needed whenever an AI action might fire, but must **never** sync via iCloud Keychain — the 3-devices-per-license model is undermined if the key silently roams to an unlicensed device, and a compromised iCloud account shouldn't also leak the AI key to an attacker's Mac. |
| License key + device-binding token | `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` | Validation needs to run on launch, potentially right after boot before an active unlock (e.g. launch-at-login) — slightly looser tier than `WhenUnlocked`, still `ThisDeviceOnly` for the same anti-roaming reason. |

Both items get a dedicated Keychain access group scoped to the app's own bundle ID only — no shared group with any other product. There's no legitimate reason for another process to read either secret, and for a non-sandboxed app, this access-group configuration is the actual boundary.

### 5.2 Network security: plain TLS, no certificate pinning — decisive

**Recommendation: standard TLS (system trust store), no pinning, for both the license server and AI provider calls.** Follows Apple's own current guidance and OWASP consensus: *"the answer to whether you should pin is probably never"* for the common case.

- **AI provider calls**: pinning would be actively wrong — Notch Pro controls neither Anthropic's nor OpenAI's certificate lifecycle; a routine CA rotation would silently break AI Quick Actions for every user until an app update ships new pins, a self-inflicted outage with no proportionate security benefit (BYO-key already means the user's own credential, not Notch Pro's infrastructure, is what's at risk).
- **License server**: Notch Pro does control this one, so pinning is *arguable* — but the operational cost (any cert rotation/CDN change risks bricking activation until an update propagates) outweighs the benefit given the blast radius is feature-gating, not funds/PII. The existing tamper-evident signed-token design is the right integrity control, not transport-layer pinning. **No pinning anywhere.**

### 5.3 AI-action gate bypass — hardening beyond what's already locked

The architecture already puts the gate check inside `AIActionEngine`, not just UI, since UI-only gating is debugger-bypassable. This adds the next-layer threat: **binary patching**, not just source inspection.

- **Realistic threat tier, stated honestly: low-moderate, not high.** Notch Pro isn't a high-value target proportionate to reverse-engineering a stripped, optimized Swift Release binary for a $22 unlock. Proportionate hardening, not DRM-grade anti-tamper — commercial anti-tamper SDKs risk the exact "fragile, breaks on OS updates" failure mode this whole document avoids.
- **Concrete steps**: entitlement is server-confirmable at activation and re-validated via the signed-token mechanism, so a patched local boolean can unlock the *local gate* but can't fabricate a validly-signed token — and the actual cost-bearing resource (AI tokens) is never something a cracked binary steals from Notch Pro, only from the user's own provider account if they also obtain a key. Basic anti-debugging is **not recommended** — disproportionate to this threat tier.

### 5.4 Carbon-hotkey threat model — scoped honestly

Carbon's `RegisterEventHotKey` is narrowly scoped by Apple specifically to avoid the keylogger threat model — it requires **no Accessibility/Input Monitoring permission at all**, because the app only ever learns "this exact registered combo was pressed," never any other keystroke. This is categorically smaller than `CGEventTap`-based systems (which see all keystrokes before filtering, hence requiring Input Monitoring) — the architecture's choice of Carbon over `CGEventTap` already reflects this, not as after-the-fact security theater.

**What non-sandboxed status adds, honestly**: not the hotkey mechanism itself — a *compromised* binary (supply-chain attack on build/notarization, not hotkey-specific) would have broader reach than a sandboxed equivalent. This is the same posture every comparable app in this category accepts (~89% of non-MAS macOS utilities run unsandboxed) — a build/supply-chain integrity concern (covered by signing + notarization + the §2.2 dSYM/CI pipeline), not something the hotkey feature specifically worsens. **No additional hotkey-specific mitigation warranted** — overstating this threat to a security-conscious developer audience would itself be a worse trust signal.

---

## 6. Privacy

### 6.1 What notarization/Gatekeeper actually requires

**Confirmed (Medium-High confidence)**: notarization is a malware/integrity scan, not a privacy-disclosure review — App Store-style Privacy Manifests/nutrition labels are an **App Store Connect submission requirement**, not a Gatekeeper/notarization one. Because distribution is non-MAS, **there is no Apple-mandated privacy disclosure to satisfy** — but this means the entire trust burden sits on Notch Pro's own privacy policy and onboarding, with no Apple-provided safety net doing any of that work.

**The one directly relevant Apple-side change (Medium-High confidence)**: macOS 16 introduces pasteboard privacy protection — apps reading the clipboard programmatically without a direct user-paste action trigger a system permission prompt. This is mechanically exactly AI Quick Actions' core mechanism (hotkey → read clipboard → send to AI). **Action items**: (1) onboarding must explain *why* clipboard access is needed and what happens to it, *before* the first AI action triggers the system prompt; (2) use the new pasteboard "detect type" methods to check content type without triggering a full read where possible, narrowing the prompt to the moment a user has explicitly pressed the hotkey.

### 6.2 GDPR — applies; the BYO-key/data-controller distinction is the key clause

**GDPR applies** regardless of TelemetryDeck's opt-in/anonymous design — territorial scope covers EU residents' data regardless of infrastructure location. The opt-in design materially reduces exposure but doesn't make GDPR inapplicable.

**The data-controller question (Medium confidence, but BYOK precedent is directly on point)**: per GDPR Art. 4(7)/4(8) and current BYOK guidance (JetBrains AI Assistant's own BYOK docs are direct precedent), **when a user supplies their own API key and Notch Pro merely routes the request, Notch Pro is acting as neither controller nor conventional processor for that specific call** — the user decides to send their own clipboard content to Anthropic/OpenAI using their own credential. Notch Pro is a technical conduit, not an entity determining purposes/means for that data flow. **This must be stated explicitly in the privacy policy**, not left implicit — silence risks users assuming Notch Pro has the same obligations toward clipboard content as toward TelemetryDeck data, when the actual relationship is between the user and their chosen AI provider.

### 6.3 CCPA — applies narrowly

CCPA's sale/sharing triggers turn on disclosure to a third party for consideration. **Notch Pro's flows don't trigger this**: TelemetryDeck data is opt-in/anonymous (not sold/shared for advertising), and the AI-provider flow is user-initiated and user-credentialed — Notch Pro never collected that clipboard content as its own data, it passed through. Standard CCPA business-privacy-policy obligations (categories disclosed, consumer-rights boilerplate) still apply regardless.

### 6.4 Concrete privacy-policy content requirements

1. **"What we collect"** — split "nothing by default" vs. "if you opt in," naming TelemetryDeck/Sentry specifically, linking to TelemetryDeck's own hosting/anonymization docs rather than just asserting it.
2. **Dedicated "AI Quick Actions and your clipboard" section**, separate from analytics: clipboard read only on hotkey press, never background/continuous; sent directly device→provider using the user's own key; explicit controller statement ("Notch Pro does not receive, store, or have access to your clipboard content or the AI response — this exchange happens directly between your device and your chosen AI provider, under that provider's own policy"); confirmation that telemetry never includes clipboard/AI content.
3. **Calendar section**: read-only, local-only, never transmitted, never logged.
4. **Licensing section**: device fingerprint hash sent (never raw hardware identifiers), activation-record retention.
5. **Standard rights section**, scoped honestly ("because we collect no personally-identifying data by default, most deletion/access requests will return 'no data found' unless you've opted into analytics or crash reporting").
6. **Update mechanism disclosure**: what Sparkle's appcast check sends (app version, macOS version).

---

## 7. Accessibility

### 7.1 Genuinely undocumented territory — research finding, not a solved problem

**Confidence: Low-Medium on the specific VoiceOver/`.screenSaver`-panel interaction; Medium-High on the general pattern.** No documented VoiceOver complaints were found for Boring Notch, NotchNook, or comparable overlay apps — informative on its own: this category likely hasn't been tested by/for VoiceOver users at all, the same reporting-bias pattern that let stability bugs go unreported for years. Apple's docs describe `.nonactivatingPanel` focus behavior precisely but say nothing about VoiceOver's accessibility-tree exposure for such panels — plausible-but-unverified, the same epistemic position the window-level spike was in before being empirically tested.

**Structural reason to expect friction (Medium confidence)**: VoiceOver's navigation model is built around the focused application/window hierarchy. A panel deliberately designed to never activate or become key/main is, by the same property that makes it a good HUD, not guaranteed to surface via VoiceOver's normal "read the frontmost app" navigation.

### 7.2 Decisive v1 scope

**Do not claim full VoiceOver support for the notch HUD overlay itself in v1. Scope it explicitly to Settings/Onboarding/Paywall, treat the HUD as visual-only with one concrete functional bridge.** Claiming support for a window class with zero precedent of being tested for it risks a false accessibility claim — worse than an honest limitation.

| Surface | Commitment |
|---|---|
| `SettingsUI`, `PaywallUI`/`OnboardingFlow` | Full VoiceOver support, standard SwiftUI accessibility modifiers — conventional `NSWindow`-backed views, no architectural reason for less. |
| Notch HUD overlay (pill/card, all widgets) | **Not VoiceOver-navigable as a HUD in v1**, stated as a known limitation. **One concrete bridge**: every HUD action must have a non-HUD equivalent path that *is* accessible — AI Quick Actions already work via global hotkey regardless of VoiceOver state; a fully accessible "Notch Pro Status" summary view in Settings (now-playing/calendar/battery as a standard list) ensures nothing is HUD-exclusive in a way invisible to VoiceOver. |
| Carbon hotkeys | Already accessibility-neutral by construction — delivery doesn't go through the window/view accessibility tree. No work needed. |

**Before any v1.x release claims more**: an actual VoiceOver user-testing session against the shipped panel — the same "verify empirically, don't assume" discipline already applied to the window-level spike.

---

## 8. Localization

**Decisive: English-only for v1. Architect for `String(localized:)` from day one (zero added cost vs. hardcoding), no translation/QA investment in any second language for v1.**

- Persona research is English-source-skewing (Hacker News, GitHub, MacRumors, Product Hunt) with zero evidence pointing at a specific non-English market to prioritize correctly.
- The locked launch-channel plan (Product Hunt, MacRumors, Reddit/YouTube) is itself English-only — localizing the product without a localized discovery channel is effort in the wrong order.
- Locked CAC strategy is founder/team time in English-language organic content — no existing distribution motion a localized build would plug into yet.
- Real opportunity cost: a small team shipping a v1 with unvalidated window-level risk should not spend translation/QA cycles before the core loop is proven — the same "grew scope before stability" pattern this whole document avoids.

Revisit trigger: concentrated non-English demand surfacing in usage data or direct requests — not a calendar date.

---

## 9. Performance Monitoring

**The locked "zero/near-zero idle CPU, ~70MB-competitive RAM" constraint currently has no enforcement mechanism. This section is the enforcement mechanism.**

### 9.1 The automated gate

A dedicated CI script (`scripts/idle-perf-gate.sh`) runs on every release candidate, blocking promotion to the beta appcast if it fails:

1. Launch the signed Release build in a clean state on a CI Mac runner (reuses existing beta-compat CI infra).
2. Idle for a fixed **10-minute** window — past launch-time transients, short enough for reasonable CI duration.
3. Sample via `powermetrics` (5-second intervals) for CPU duty-cycle plus process-specific RSS.
4. **Hard thresholds, not relative-baseline drift detection**: idle CPU must stay **under 1% sustained average**; RSS must stay **under 90MB** (20MB headroom above the ~70MB target, accounting for more widgets than MediaMate's single-purpose scope).
5. **Fail the build**, not warn, on either threshold — consistent with the crash-free and dSYM-upload gates already specified.

**Why hard thresholds, not relative drift**: CI performance-testing practice shows run-to-run variance makes baseline-comparison gates a frequent source of flakiness, which trains teams to ignore or bypass them over time — operationally equivalent to no gate, and exactly the failure mode that let NotchNook/Boring Notch's efficiency erode release over release. A fixed ceiling has no "only 3% worse, that's noise" escape hatch.

### 9.2 Per-widget attribution

Run the gate in two configurations: all widgets enabled (realistic default), and each widget individually toggled off, diffing the delta — isolates *which* widget's footprint grew if the aggregate regresses, rather than only learning something got worse.

---

## 10. Testing Strategy

### 10.1 Unit tests — prioritized by module risk

| Module | Priority | Required test(s) |
|---|---|---|
| `NotchWindowController` | **Highest** | Codify the exact spike-found bug as a permanent regression guard: assert `isFloatingPanel = true` then `.level = .screenSaver` results in `panel.level == .screenSaver`, not silently reset. Prefer structuring the setup as a single `configureForNotchOverlay()` method enforcing order internally (property-setting order private) over just catching the wrong order after the fact — makes the bug class impossible to reintroduce, not just caught. |
| `NotchGeometryProvider` | High | Nil-`auxiliaryTopLeftArea`/`auxiliaryTopRightArea` (confirmed-empirically-nil on external displays) produces graceful degradation, not a crash/NaN; recomputation fires correctly on simulated display-change notification. |
| `WidgetRegistry` | High | Register → deactivate → assert zero retained `EventBus` continuations — the direct regression guard against Boring Notch's leak pattern. |
| `LicenseManager` | High | Offline-grace-period state machine (valid+no-network=unlocked; expired+no-revalidation=AI-only soft-lock); tier-comparison entitlement logic asserted as a real test, not just stated policy. |
| `AIActionEngine` | Medium-High | License check happens before any network call (assert provider mock never invoked when unlicensed); each `AIActionError` case maps to the correct event; structural assertion that no error case's associated value can carry a `String` capable of holding clipboard text. |
| `HotkeyManager` | Medium | Registration-failure path (mocked Carbon error) produces the correct Settings-banner event, not silent failure. |

### 10.2 Integration test — the EventBus flow

**Required: hotkey → `AIActionEngine` → widget, end-to-end through the real `EventBus`** (only network/provider layer mocked). Publish a synthetic `.hotkeyPressed(.aiSummarize)`, assert the engine picks it up via the real `AsyncStream`, checks licensing, calls the mocked provider, publishes `.aiResultReady` — assert the widget's view model (subscribed via the real bus) reflects it. This turns the architecture doc's documented signature-feature flow into an executable test, the way to catch a future regression (e.g. adding v2's `.notificationReceived` case) accidentally breaking fan-out to v1 subscribers.

### 10.3 UI/snapshot tests

Snapshot each widget's pill/expanded content against representative states: `MediaWidget` with/without now-playing, `CalendarWidget` granted/denied/empty, `AIActionWidget` success/each-error-case/paywall-nudge (covering every state in §1's table), `FileShelfWidget` with 0/1/many items. Pinned macOS/Xcode CI image to avoid cross-version rendering false positives.

### 10.4 Manual QA checklist — multi-display and fullscreen-overlay (explicitly unproven)

**This is the one area the spike itself never validated — "not yet tested: floating above an actual fullscreen app." Any release touching `NotchWindowController`, `NotchGeometryProvider`, or `DisplayChangeObserver` requires this checklist before shipping. It cannot be skipped on the theory automated tests cover it — they explicitly don't, since real fullscreen-app/multi-display interaction needs real hardware.**

- [ ] Panel stays visible/correctly positioned entering/exiting native fullscreen in 2+ third-party apps
- [ ] Panel doesn't crash/corrupt when a fullscreen app is force-quit while showing
- [ ] External display with no physical notch: app degrades gracefully (MVP's explicit requirement), doesn't crash or misplace
- [ ] Disconnect external display mid-session: geometry recomputes correctly back to internal-only, no stale frame
- [ ] Sleep/wake with panel showing: re-establishes correct level/position post-wake
- [ ] Space switch with panel showing: `collectionBehavior` actually holds it in place
- [ ] Full 10-minute idle window on real hardware with Activity Monitor open, cross-checked against the automated `powermetrics` gate reading — at least once per release, so "passes CI" and "looks like 0% to a real user" never silently diverge

---

## Summary Table

| Section | Key decision | Traces to |
|---|---|---|
| Error handling | Card-level inline errors for in-flow failures; Settings banners for background/infra; no auto-retry loops | No-polling constraint; existing AI-gate-in-card pattern |
| Crash reporting | Window-level lifecycle is rank-1 risk; 99.5% crash-free floor (99.0% hard gate) for v1 | Documented spike fragility; Sentry industry benchmarks |
| Telemetry | New `sessionResourceAnomaly` event, 2%-of-sessions alert threshold | Direct answer to "catch NotchNook's bug in week 1" |
| Logging | Clipboard/AI content never logged at any level, enforced by type | Most sensitive data this app touches |
| Security | No certificate pinning anywhere; proportionate anti-bypass; Carbon hotkey threat is narrow by design | Apple's pinning guidance; BYO-key cost model |
| Privacy | Explicit data-controller/BYOK clause; macOS 16 pasteboard-prompt handling | GDPR/CCPA research; locked BYO-key architecture |
| Accessibility | Full VoiceOver for Settings/Onboarding/Paywall; HUD explicitly out of scope v1, with functional bridge | No category precedent either way; honest scope over false claim |
| Localization | English-only v1, `String(localized:)` from day one | Persona/channel research is English-only |
| Performance monitoring | Hard-threshold CI gate: <1% idle CPU, <90MB RSS, per-widget attribution | Locked zero-idle-CPU constraint; CI-flakiness research |
| Testing | Window-level-ordering regression test is canonical; manual checklist gates any window/geometry-touching release | Documented fragility + explicitly-unvalidated multi-display/fullscreen status |

## Sources

- `docs/architecture/system-architecture.md`, `docs/strategy/product-strategy.md`, `docs/strategy/monetization-strategy.md`, `docs/strategy/distribution-strategy.md`
- `docs/research/competitor-analysis.md`, `docs/research/user-personas.md`, `docs/architecture/tech-stack-decision.md`
- `Spikes/WindowLevelSpike/Sources/WindowLevelSpike/AppDelegate.swift`
- Crash-free benchmarks: Sentry Release Health docs, Luciq/Instabug benchmarking, MWM glossary
- dSYM/symbolication: Sentry dSYM + macOS guide docs
- Pasteboard privacy (macOS 16): MacRumors, 9to5Mac, Michael Tsai's blog, Lapcat Software
- GDPR/BYOK: JetBrains AI Assistant BYOK docs, Usercentrics controller-vs-processor guide
- CCPA: California AG CCPA page
- Certificate pinning: Apple Identity Pinning docs, OWASP Pinning Cheat Sheet, Cloudflare
- Carbon hotkey permission model: Electrobun issue #334, Quicopy blog
- Idle CPU CI tooling: powermetrics docs, XCTCPUMetric docs
- Notarization scope: Apple notarization + Gatekeeper docs

## Critical Files for Implementation

- `Sources/NotchCore/NotchWindowController.swift` — ordering bug fix + regression test, highest-priority breadcrumb instrumentation
- `Sources/AIActionEngine/AIActionEngine.swift` — error-case taxonomy, clipboard-never-logged enforcement, gate-before-network-call ordering
- `Sources/NotchCore/EventBus.swift` — extended `AppEvent`/`AIActionError` cases, integration-test target
- `Sources/Analytics/AnalyticsEvent.swift` — new `sessionResourceAnomaly` closed-enum case
- `Sources/Licensing/LicenseManager.swift` — Keychain access-control config, offline-grace-period unit tests
- New: `scripts/idle-perf-gate.sh` — hard-threshold idle CPU/RAM release gate, wired into existing beta-compat CI lane
