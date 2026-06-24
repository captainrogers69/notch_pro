# Notch Pro — Project Progress Report

*Generated: 2026-06-24. Updated manually as phases complete.*

---

## Status Overview

| Phase | Category | Status | Output |
|---|---|---|---|
| 1 | Research | ✅ Done | `docs/research/competitor-analysis.md` |
| 2 | Research | ✅ Done | `docs/research/user-personas.md` |
| 3 | Architecture | ✅ Done | `docs/architecture/tech-stack-decision.md` |
| 4 | Strategy | ✅ Done | `docs/strategy/product-strategy.md` |
| 5 | Architecture | ✅ Done | `docs/architecture/system-architecture.md` |
| 6 | Strategy | ✅ Done | `docs/strategy/monetization-strategy.md` |
| 7 | Strategy | ✅ Done | `docs/strategy/distribution-strategy.md` |
| 8 | Production | ✅ Done | `docs/production/production-readiness.md` |
| 9 | Growth | ✅ Done | `docs/strategy/growth-launch-plan.md` |
| 10 | Implementation | 🔲 Pending | actual Swift/SwiftUI codebase |

---

## Research (Phases 1–2)

### Phase 1 — Competitor Analysis ✅
- 21 apps mapped (not the 6 surface-level ones)
- Alcove archived; Boring Notch/NotchNook efficiency-rot documented
- 5 unclaimed market gaps identified for MVP scoping
- **Key finding:** no competitor has shipped usable AI Quick Actions

### Phase 2 — User Personas + Feature Ranking ✅
- 7 personas built from HN/Reddit/MacRumors/GitHub data
- 4-tier feature demand ranking
- **Key finding:** AI Quick Actions = Tier-1, uncontested, lowest technical risk of any top-demand item

---

## Architecture (Phases 3, 5)

### Phase 3 — Tech Stack Decision ✅
- Pure native Swift/SwiftUI+AppKit locked — Flutter (hybrid or pure) rejected
- WindowLevelSpike built and verified: `.screenSaver` + `collectionBehavior` overlay works on internal display
- Bug found and fixed in spike: `isFloatingPanel = true` silently resets `.level`
- **Not yet proven:** fullscreen-overlay behavior, multi-display correctness

### Phase 5 — System Architecture ✅
- Module boundaries defined: `NotchCore`, `AIActionEngine`, `WidgetKit`, `Licensing`, `Analytics`, `UpdateController`
- Sparkle (updates), TelemetryDeck (anonymous opt-in telemetry), Sentry (crash reporting) selected
- Tier-based licensing design with offline grace period
- EventBus/AppEvent async pub-sub pattern locked
- Carbon `RegisterEventHotKey` chosen over `CGEventTap` (no Input Monitoring permission needed)

---

## Strategy (Phases 4, 6, 7)

### Phase 4 — MVP/V2/V3 Product Scope ✅
**MVP ships:**
- Notch HUD core (internal display only)
- Zero/near-zero idle CPU + RAM (architectural constraint, not a toggle)
- AI Quick Actions (clipboard → hotkey → notch card, BYOK, 4–6 fixed actions)
- Media now-playing controls
- Basic calendar widget + battery/system status
- Drag-and-drop file shelf (minimal)
- Update-resilience process (48h compatibility commitment from day one)

**MVP explicitly cuts:** multi-display, notifications HUD, live task progress, general quick-action launcher, calendar one-click join — all deferred to V2 with documented technical reasons.

**V2:** notifications HUD, multi-display (post dedicated spike), live task progress, general quick-action launcher, AI Quick Actions v2 (custom prompts, model selection)

**V3:** context-aware automation, agentic AI actions, team/B2B tier, platform-risk hedge if Apple ships Dynamic Island for Mac

### Phase 6 — Monetization Strategy ✅
- $22 one-time Pro (above the $15–25 category ceiling — justified by AI Quick Actions uniqueness)
- Hybrid AI pricing: BYOK for v1; hosted/metered option for v2 once usage data supports it
- Paid acquisition ruled out (cited evidence: $5K CAC → 0 customers in this category)
- Free tier with 7-day trial, not freemium — freemium risks training users to never pay

### Phase 7 — Distribution Strategy ✅
- Direct-only launch (notchpro.app or similar), no App Store
- Setapp deferred minimum 6 months post-launch; may be permanently ruled out — Setapp rules forbid the tier-based licensing system already built, and its revenue share undermines the $22 one-time model
- Launch channels: Product Hunt, MacRumors comparison threads, Reddit/YouTube (organic lane no competitor has claimed)

---

## Production Readiness (Phase 8)

### Phase 8 — Production Readiness ✅
- **Error handling:** card-level inline errors for in-flow failures; Settings banners for background/infra; no auto-retry loops (no-polling constraint)
- **CI gates (hard — fail build, not warn):**
  - 99.5% crash-free sessions to leave beta; 99.0% hard floor blocks any release
  - Idle CPU < 1% sustained average
  - RSS < 90MB
  - dSYM upload must succeed before notarization/distribution
- **Crash reporting:** window-level/`collectionBehavior` lifecycle = rank-1 crash risk; Sentry breadcrumbs at `NotchWindowController` level-set + display-change handler
- **New telemetry event:** `sessionResourceAnomaly` — fires at most once/session if idle CPU >5% or RSS >2× target; 2%-of-sessions alert threshold; direct answer to "catch NotchNook's battery-drain bug in week 1 not year 2"
- **Logging:** clipboard + AI response content never logged at any level (enforced by type, not just convention)
- **Security:** no certificate pinning anywhere; BYOK means Notch Pro is technical conduit (neither GDPR controller nor processor for AI calls)
- **Privacy:** macOS 16 pasteboard-prompt handling required; explicit BYOK data-controller clause in privacy policy
- **Accessibility:** full VoiceOver for Settings/Onboarding/Paywall; HUD overlay explicitly out of scope v1 with one functional bridge (accessible Settings status view covers all HUD-only content)
- **Localization:** English-only v1; `String(localized:)` from day one; no translation investment until a specific non-English market is proven
- **Testing:** window-level ordering regression test is canonical; manual QA checklist required for any release touching `NotchWindowController`/`NotchGeometryProvider`/`DisplayChangeObserver`

---

## Pending

### Phase 9 — Growth Strategy + 90-Day Launch Plan 🔲
Not started. Covers:
- Pre-launch channel strategy (Product Hunt, MacRumors, Reddit/YouTube)
- Beta recruitment + TestFlight rollout
- Launch-day execution playbook
- 90-day post-launch growth targets and feedback loops
- Influencer/YouTuber outreach (the organic lane no competitor has claimed)

### Phase 10 — Implementation 🔲
Not started. Pre-conditions met:
- Architecture locked and spiked
- Module boundaries defined
- All production constraints documented (CI gates, security, privacy, logging)
- MVP scope locked with explicit cut list and rationale

Starting point: `Spikes/WindowLevelSpike/` — the proven window-level mechanism is the chassis everything builds on.

---

## Key Locked Decisions (Do Not Revisit)

| Decision | Rationale |
|---|---|
| Pure Swift/SwiftUI+AppKit | Flutter hybrid proven to be an unstable overlay mechanism; native is the only correct technical path |
| AI Quick Actions as MVP centerpiece | Only uncontested gap in 21-app competitive landscape; highest demand, lowest technical risk |
| Multi-display deferred to V2 | Not yet proven — committing unvalidated foundation to v1 deadline = Alcove/NotchNook bug pattern |
| Notifications HUD deferred to V2 | Highest technical risk in roadmap; per-app private notification APIs have no clean solution |
| Direct-only distribution | Setapp rules conflict with licensing system already built |
| No paid acquisition | Category-specific evidence: $5K CAC → 0 customers |
| Hard CI gates (not drift-based) | Drift gates are documented to get flaky and ignored — the exact mechanism that let NotchNook's efficiency rot go undetected |
| BYOK for AI v1 | Avoids per-call cost exposure and positions Notch Pro as privacy-preserving conduit (no clipboard data ever touches Notch Pro's infra) |
