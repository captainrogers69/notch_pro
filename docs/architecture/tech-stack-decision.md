# Notch Pro — Architecture Decision & Phased Research Plan

## Context

Notch Pro is a new, venture-scale ($500K+) macOS app that turns the MacBook notch into a "Dynamic Island" experience: an always-visible overlay hugging the notch with live activities, media controls, notifications, widgets, drag-and-drop, quick actions, and AI actions, plus normal full-window screens for settings/onboarding/paywall. The working directory is empty — this is a greenfield project, no existing code to migrate.

The full brief requests an exhaustive cross-functional research package (competitor SWOT, personas, product strategy, tech stack, system architecture, monetization, distribution, production readiness, growth/90-day plan, engineering phases). Before any of that can be scoped concretely, the foundational technology choice has to be locked, because it constrains nearly everything downstream (team hiring profile, CI/codesigning pipeline, distribution channel, even which competitor precedents are relevant). The user's immediate, explicit ask this round was to resolve that one decision: **hybrid (Swift core + Flutter for settings/onboarding/paywall) vs. pure SwiftUI vs. pure Flutter Desktop.**

Decision: **scope this plan to the architecture decision only.** The remaining sections of the brief (competitor analysis, personas, monetization, distribution, growth plan, etc.) will be tackled in separate, focused follow-up passes — each backed by sourced research agents the same way this decision was, rather than compressed into one shallow pass. A phased roadmap for those follow-ups is included at the end of this plan.

Research backing this decision (via two parallel research agents, all claims sourced and confidence-tagged):
- Apple's notch-geometry APIs (`NSScreen.safeAreaInsets`, `auxiliaryTopLeftArea`/`auxiliaryTopRightArea`), the `NSWindow.level = .screenSaver` + `collectionBehavior` (`.fullScreenAuxiliary` + `.canJoinAllSpaces`) trick required to float over fullscreen apps, and the sandbox-vs-Accessibility/Carbon-hotkey constraints.
- Flutter Desktop's macOS maturity, window-shape/transparency/multi-window limitations, and the complete absence of any documented production app that mixes Flutter windows with native AppKit windows in one bundle.
- Real-world precedent: all 6 major existing notch/Dynamic-Island-clone apps (Boring Notch, NotchNook, TopNotch, DynamicLake, MediaMate, Alcove) are native Swift, and all 6 distribute outside the Mac App Store — same pattern as adjacent deep-system-integration utilities (Bartender, CleanShot X, Ice, One Switch).

## Decision: Pure Native (Swift/SwiftUI + AppKit/Core Animation/Metal)

**Reject both the Hybrid and pure-Flutter options. Build the entire app — including settings, onboarding, and the paywall — in Swift/SwiftUI, dropping to AppKit/Core Animation/Metal only where the notch HUD needs it.**

### Decision matrix

| Dimension | Hybrid (Swift core + Flutter UI) | Pure Native (Swift/SwiftUI) | Pure Flutter Desktop |
|---|---|---|---|
| Notch HUD rendering/animation | Native for the part that matters (same as middle column) | Full capability: Core Animation/Metal/SwiftUI for notch-hugging shapes, blur, live-activity morphs | **Not viable.** No non-rectangular window shape support, no notch API, no documented fine-grained `NSWindow.level` control — would need a native AppKit escape hatch for the one component the product is named after |
| Native system integration (notch geometry, window levels, media remote, hotkeys, Accessibility) | Core engine has full access (it's the same native code as middle column) | Direct, first-class access to every required API | Same APIs only reachable via platform channel down to native Swift — you still build and maintain the native layer, plus a marshalling layer on top |
| Performance (CPU/mem/binary size, 24/7 background utility) | Worse: pays Skia/Impeller + Dart VM/AOT cost permanently for screens opened rarely, while the always-on HUD still needs the full native stack underneath | **Best:** single runtime, smallest binary, lowest idle CPU/RAM — critical for a process that runs continuously | Worst: Flutter renderer + Dart runtime resident for an app whose pitch is "near-zero footprint," directly contradicting the category |
| Dev speed for settings/onboarding/paywall | Faster only if the team has materially stronger Dart than Swift skill today — a team-skill argument, not a technology one | SwiftUI is now fast for exactly this class of screen (forms, lists, `StoreKit` paywalls); no second language to learn | Fast in isolation, but that speed never transfers to the HUD — the 80% of the product that's actually hard |
| Long-term maintainability | Two runtimes, two languages, one bespoke event bus with no upstream maintainer — a permanent tax | One runtime, one language, one mental model | In practice degrades toward two runtimes anyway once the native escape hatch is added — just undocumented and unproven |
| Distribution complexity (codesign/notarize, sandbox) | Worst: codesign/notarize a bundle with both a Swift binary and an embedded Flutter engine, two toolchains in CI | Single toolchain, single pipeline — matches every real-world precedent in this category | Adds a second toolchain for a macOS-only product where Flutter's main selling point (cross-platform reuse) has zero value here |
| Security/sandbox posture | Inherits non-sandboxed posture **plus** a second runtime's attack surface and an unaudited custom IPC boundary | Matches the proven, well-understood posture of every comparable app | Same non-sandboxed requirement, plus Flutter's platform-channel bridge as additional unaudited surface |

### Why the Hybrid premise fails

"Use Flutter for the easy parts" is the wrong frame for this product. The parts Flutter would help with (settings/onboarding/paywall) were never the bottleneck — SwiftUI is already good at them. The parts that are genuinely hard — `NSWindow.level`/`collectionBehavior` fragility, sandbox-vs-Accessibility tension, Carbon vs. `CGEventTap` hotkey tradeoffs — are exactly what Flutter cannot touch, and the Hybrid option still requires the Swift core to solve them unaided. Hybrid pays the full permanent cost of a second runtime to save effort on the one part of the app that was never going to be the bottleneck. Its single real selling point — cross-platform reuse — is worth zero here: the notch doesn't exist on Windows/Linux, and the brief has no cross-platform ambition. Paying for an option you've already decided never to exercise is waste, not hedging. The architecture is also unproven in the wild (no documented shipped app mixes Flutter and native AppKit windows in one bundle) — a $500K funded effort with a real deadline shouldn't be the one discovering why in production.

### Steelman — when each alternative would actually be correct

- **Pure Flutter** would be right if the roadmap genuinely included Windows/Linux/mobile within the funded horizon (it doesn't — this is Mac-hardware-specific), or if the "hug the notch precisely / float over fullscreen apps" requirement were dropped entirely (at which point it's no longer this product).
- **Hybrid** would be right if the company already had a large, mature Flutter codebase to share components from (sunk cost amortized elsewhere), a dedicated Flutter sub-team with enough headcount that two toolchains isn't a coordination tax, or someone in-house had already proven the Flutter+AppKit-in-one-bundle pattern on a prior project. None of these are true for a greenfield build — Hybrid becomes defensible only when the second-runtime cost is already paid for by something else in the business, never when introduced fresh for this app.

### Immediate technical risks to spike early (validate before committing further)

1. The `NSWindow.level = .screenSaver` + `.fullScreenAuxiliary` + `.canJoinAllSpaces` combination for floating over other apps' fullscreen windows — documented as fragile (e.g. overriding `canBecomeKey`/`canBecomeMain` can crash ~3s after window show). **Status: spiked and confirmed working** (`Spikes/WindowLevelSpike/`) — found and fixed a real bug along the way (`isFloatingPanel = true` silently resets `.level` back to `.floating`; must set `.level` last). Visually verified via screenshot on real hardware, twice. Not yet tested: floating above an actual fullscreen app (only normal-desktop visibility confirmed so far).
2. Confirm the non-sandboxed, direct-distribution path early (Developer ID signing + notarization, outside the Mac App Store) — required by the Accessibility/Carbon-hotkey constraints and matches 100% of researched precedent. **Status: blocked** — only "Apple Development" (debug) certificates found on this machine, no "Developer ID Application" certificate, no notarytool credential profile. Needs an Apple Developer Program enrollment + cert generation, an account-level action for the user.

### Starting module structure (once this decision is acted on)

- `NotchPro.xcodeproj` / `Package.swift` — single project root, no Flutter module/pubspec to integrate
- `Sources/NotchCore/NotchWindowController.swift` — owns window level/collectionBehavior config and notch-safe-area geometry; isolate early given the documented fragility
- `Sources/NotchCore/MediaRemoteController.swift` — `MPNowPlayingInfoCenter`/`MPRemoteCommandCenter` integration
- `Sources/NotchCore/HotkeyManager.swift` — Carbon `RegisterEventHotKey` (sandbox-safe path), kept separate from any future `CGEventTap`/Accessibility work
- `Sources/SettingsUI/`, `Sources/PaywallUI/` — SwiftUI, same codebase, same build/codesign/notarize pipeline as the core

## Verification

- Build the two spikes listed above (window-level/fullscreen-overlay behavior; non-sandboxed notarized build) before writing product features on top of them — this is the only part of the decision that's empirically uncertain rather than settled by research.
- Confirm idle CPU/RAM in Activity Monitor for the spike app stays near-zero — this is the product's core promise and the main quantitative reason native won over Flutter.
- Re-validate notch geometry handling on both an internal notch display and an external display (no notch) per the documented gotcha that `safeAreaInsets` returns zero on external screens.

## Phased roadmap for the rest of the brief (separate follow-up passes, same research rigor as this one)

1. Competitor analysis + full SWOT (features, pricing, complaints, business model per competitor) — **done, see `docs/research/competitor-analysis.md`** (21 apps profiled, category patterns, SWOT, market gaps)
2. User personas + jobs-to-be-done + feature demand ranking — **done, see `docs/research/user-personas.md`** (7 personas, sourced JTBD/pain points, 4-tier feature ranking)
3. Product strategy: MVP / V2 / V3 scope and sequencing — **done, see `docs/strategy/product-strategy.md`** (AI Quick Actions = MVP centerpiece, multi-display + notifications HUD deliberately deferred to v2 pending dedicated spikes)
4. Full system architecture: module boundaries, state management, event/plugin/settings/analytics/licensing/update systems (deepens the module structure above) — **done, see `docs/architecture/system-architecture.md`** (Sparkle for updates, TelemetryDeck+Sentry opt-in analytics, tier-based licensing to avoid NotchNook's trust failure, internal-only widget protocol)
5. Monetization strategy: free/Pro/Team tiers, pricing model, revenue/CAC estimates — **done, see `docs/strategy/monetization-strategy.md`** ($22 one-time Pro, hybrid BYO-key→hosted-AI model, no paid acquisition — direct evidence it fails this category)
6. Distribution strategy: direct download vs. Setapp (Mac App Store ruled out by this decision's technical constraints) — **done, see `docs/strategy/distribution-strategy.md`** (direct-only at launch; Setapp re-evaluated at 6mo as reach-only, never as Pro-tier revenue channel — its rules forbid the licensing mechanism Pro depends on)
7. Production readiness: error handling, crash reporting, telemetry, security, privacy, accessibility, localization, testing strategy — **done, see `docs/production/production-readiness.md`** (99.5% crash-free gate, hard idle-CPU CI gate, English-only v1, VoiceOver scoped to non-HUD surfaces, BYOK data-controller privacy clause)
8. Growth strategy + 90-day launch plan (viral loops, referral, Product Hunt, Reddit, SEO)
9. Engineering execution plan across Research → Architecture → Prototype → MVP → Beta → Launch, with deliverables/risks/timeline/dependencies per phase

Each will be run the same way this one was: targeted research agents for grounding facts, then synthesis into a decisive, sourced recommendation — not generic filler.
