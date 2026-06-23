# Notch Pro — MVP / V2 / V3 Product Scope

*Builds directly on `docs/architecture/tech-stack-decision.md`, `docs/research/competitor-analysis.md`, `docs/research/user-personas.md`. Pure native Swift/SwiftUI/AppKit architecture is locked. The window-level notch-overlay mechanism is spiked and confirmed working on the internal display only — fullscreen-overlay behavior and multi-display behavior are NOT yet proven (see Sequencing Logic, below). Every scope decision here is constrained by that fact.*

---

## 1. MVP (v1)

**Design principle:** every MVP feature must (a) map to a Tier-1 demand item or a baseline-table-stakes requirement, (b) be achievable on the currently-proven technical foundation without a second unvalidated spike, and (c) justify why it cannot wait six weeks for v2. Anything that fails any of the three is cut, no matter how requested.

### 1.1 Shipped in MVP

**Notch HUD core (always-on overlay, internal display only)**
- `NSWindow.level = .screenSaver` + `collectionBehavior` overlay hugging the physical notch geometry, expand/collapse interaction (hover or click to grow into the "island" shape), shrink back to pill.
- **Serves:** retention (this is the product — without it there is no app) and is the precondition for every other feature. Can't wait — it's not a feature, it's the chassis.

**Zero/near-zero idle CPU and RAM**
- Engineering target, not a toggle: event-driven (no polling loops), idle CPU effectively 0% in Activity Monitor, RAM target competitive with MediaMate's ~70MB.
- **Serves:** retention, and indirectly revenue — this is Tier 1's #4 item and the explicit reason users are already migrating off NotchNook/Boring Notch toward Notchy/Seam/DynamicHorizon. It is the only item in the entire competitor set that functions as a pure dealbreaker: present it's invisible, absent it's an uninstall. It cannot wait for v2 because it is not a layer you bolt on later — it has to be the architecture from commit one. Retrofitting efficiency onto a feature-bloated v1 is exactly the trap NotchNook and Boring Notch are stuck in 2+ years later.
- **Why this beats "ship more, fix later":** the competitor research shows efficiency-as-an-afterthought is structurally hard to undo (NotchNook: unresolved 2+ years). Building this in V1 is cheaper than fixing it in V1.5.

**AI Quick Actions (clipboard → AI, hotkey-triggered)**
- 4–6 fixed actions (Summarize, Explain, Fix Grammar, Translate, Explain Error) triggered by a global hotkey (Carbon `RegisterEventHotKey`, the sandbox-safe path already chosen in the architecture doc) on the current clipboard selection, result rendered in an expanded notch-resident card. Bring-your-own-API-key for v1 (Claude/OpenAI), not a hosted backend.
- **Serves:** user delight (it's the single feature most likely to make someone go "wait, it does *that*?") and revenue (justifies pricing above the $15–25 category ceiling — see Section 4). Cannot wait for v2: this is the single most uncontested gap identified across all 21 competitors and 7 personas — only 2 weak attempts exist in the entire category, and a fast-moving competitor (or Apple itself, via Apple Intelligence) closing this gap before Notch Pro ships it would erase the entire reason to enter a crowded, low-ARPU category late. First-mover advantage on this specific item is the business case for entering at all.
- **Scope discipline:** v1 ships fixed actions only, not a user-programmable action builder, not multi-step agent chains, not in-app model hosting/billing. Those are v2/v3 (see below) — the v1 bet is "prove the hotkey-to-clipboard-to-notch loop is delightful," not "build an AI platform."

**Media now-playing controls**
- `MPNowPlayingInfoCenter`/`MPRemoteCommandCenter` integration, play/pause/skip, album art in the notch shape.
- **Serves:** retention (daily-habit trigger — every user has something playing, multiple times a day) and credibility. Baseline table-stakes per the persona research; every one of the 21 competitors has this. Cannot wait — shipping without it isn't "lean MVP," it's "obviously broken" to anyone who's used a competitor, which kills the first-impression Product Hunt/review cycle the launch plan depends on.

**Basic calendar widget + battery/system status**
- Read-only next-meeting display, battery %, basic system stats (CPU/RAM) in the expanded view.
- **Serves:** retention (glanceable, no-click value, multiple times a day) via table-stakes parity. Cannot wait for the same reason as media controls — its absence reads as an unfinished product in every competitor comparison review, which is the exact review-site context (getseam.app, MacStories) this product will be judged in at launch.

**Drag-and-drop file shelf (minimal version)**
- Drag a file onto the notch, it docks in a horizontal shelf, drag back out to anywhere (Finder, Slack, email). No tagging, no auto-categorization, no cloud sync.
- **Serves:** retention. Explicitly flagged in the persona research as "necessary for parity, not sufficient for differentiation" — meaning shipping it isn't a differentiation bet, it's a parity tax that must be paid before differentiation features get a fair hearing. It is cheap to build (no new system integration risk — it's drag/drop within an already-existing window) relative to its parity value, which is why it clears the bar despite not being a Tier-1 item.

**Update-resilience commitment (process, not a feature toggle, but scoped into MVP timeline)**
- Internal target: macOS beta compatibility testing starts the day Apple ships a beta, fix turnaround target publicly committed to (e.g., "48 hours") starting at v1 launch.
- **Serves:** retention and trust (cross-cutting factor every persona cited as a reason to abandon a competitor). This is not a code feature so it has no separate engineering line item, but it must be operational from day one, because it's a trust claim — making it starting at v2 means the v1 cohort already has a reason to distrust the app by the time v2 ships.

### 1.2 Explicitly excluded from MVP (the discipline check)

**Correct multi-display / external-monitor behavior — Tier 1, #3 demand item. CUT from MVP.**
Why it's tempting: it's a universal competitor weak point and the cleanest "we actually fixed this" claim available — strong demand specifically from developers and content creators.
Why it's cut anyway: it is not yet technically de-risked. The spike (`Spikes/WindowLevelSpike/AppDelegate.swift`) confirms notch-geometry detection and window-level overlay work on the **internal display only** — `safeAreaInsets`/`auxiliaryTopLeftArea` returning correctly on an external (non-notched) display, and the overlay behaving correctly when windows move between displays, is explicitly flagged as unverified in the architecture doc. Promising the category's hardest, most-failed feature on an unproven technical foundation, under v1 deadline pressure, is how Alcove and NotchNook ended up with their worst, longest-unresolved bug categories. Ship v1 cleanly correct on the internal display (i.e., don't silently misbehave on external displays — degrade gracefully, don't crash or misplace), then spend a dedicated spike validating the external-display case before building the feature for real in v2.

**Unified cross-app notifications HUD — Tier 1, #2 demand item, the single most-repeated request in the entire research effort. CUT from MVP.**
Why it's tempting: it's the most uncontested retention-and-virality opportunity in the whole feature set short of AI actions — MediaMate's explicit refusal to build it left real, named demand on the table.
Why it's cut anyway: it is the highest-technical-risk item in the entire roadmap. Each messaging surface (Slack, Discord, WhatsApp, iMessage, email) has its own private notification API or no API at all — this is explicitly called out in the competitor research as "presumably why nobody has shipped a clean version." Building this against an MVP deadline means either shipping it badly (replicating Alcove/Boring Notch's stability bug pattern) or blowing the v1 timeline. It is also additive, not foundational — nothing else in the roadmap depends on it existing first. Sequenced for v2 once the core HUD chassis, hotkey system, and AI-action infrastructure are stable and battle-tested in production, so the notifications work happens on a proven base rather than a brand-new one.

**Live/persistent task progress (builds/CI/renders/downloads) — Tier 2. CUT from MVP.**
Tempting because it's a clean differentiator (only Alcove did it, and Alcove just archived). Cut because it's persona-niche (developers + content creators specifically, not broad), and it requires a generalized "live activity" rendering and update-throttling system in the notch UI that the AI Quick Actions result card and notifications HUD will also need — building it first, alone, means building that infrastructure twice. Correctly sequenced into v2 alongside notifications, once one shared "live activity surface" abstraction can serve both.

**Raycast-style quick-action launcher (general-purpose, user-configurable) — Tier 2. CUT from MVP.**
The hotkey infrastructure for this is the *same* infrastructure AI Quick Actions needs (Carbon hotkey registration, notch-resident result rendering). MVP ships a narrow, fixed version of this exact mechanism scoped specifically to AI actions. Building the fully general, user-configurable action launcher (custom scripts, shell commands, arbitrary user-defined actions) on top of that proven hotkey path is real but separable work — it's a platform feature, not a single feature, and platform features earn their place once the narrow version has proven users actually reach for the hotkey daily.

**Meeting/calendar one-click join — Tier 2. CUT from MVP.**
Moderate-strength demand (remote workers, secondarily students), and it requires deeper Calendar.app/Zoom/Meet URL-scheme integration than the read-only calendar widget MVP ships. The read-only widget proves the calendar surface is wanted at all; one-click join is the natural v2 deepening once that's validated, not a parallel v1 bet.

**Focus/notification auto-suppression tied to context — Tier 3. CUT from MVP (correctly, not even a close call).**
Persona-niche (content creators/remote workers/students), and it logically depends on the notifications HUD existing first (you can't "auto-suppress" a notification surface you haven't built). Strictly a v2/v3 item.

**CLI/terminal integration, color-picker tools — Tier 3. CUT from MVP.**
Single-persona features (developers only; designers only, respectively). QuakeNotch proves a narrow audience will adopt a dedicated tool for the CLI case, but that's an argument for a focused v3 niche play, not a justification for diluting a bloat-resistant MVP aimed at broad Tier-1 demand.

---

## 2. V2

Sequenced immediately after MVP ships and the core HUD/hotkey/efficiency baseline is proven stable in production (not in a lab — real users, real macOS point releases, real multi-app environments).

**Unified cross-app notifications HUD.** The biggest single v2 bet. Start with the 2–3 highest-demand surfaces (Slack, iMessage, Discord) rather than attempting universal coverage at once — ship narrow-but-correct before broad-but-buggy, the opposite of the failure pattern documented for every competitor that grew scope too fast.

**Correct multi-display behavior.** Gate this behind its own dedicated technical spike (separate from the v2 feature-build timeline) that specifically validates `safeAreaInsets`/`auxiliaryTopLeftArea` on external displays and overlay persistence across display changes, before committing it to a release. This is the single highest-leverage differentiation claim available ("the only notch app that gets external monitors right") and it is worth doing once, correctly, rather than shipping a version that just adds Notch Pro to the list of apps with a documented external-display bug.

**Live/persistent task progress** (builds/CI/renders/downloads), built on a shared "live activity" rendering abstraction reused by the notifications HUD and a deepened AI Quick Actions result surface.

**General-purpose quick-action launcher**, generalizing the v1 AI-hotkey infrastructure into a user-configurable action system (custom scripts/commands, not just the fixed AI set).

**Meeting/calendar one-click join**, deepening the v1 read-only calendar widget.

**AI Quick Actions v2**: user-defined custom actions/prompts (not just the fixed 4–6), model selection (Claude vs. GPT vs. on-device), and — if v1 usage data supports it — a hosted/metered option as a revenue lever instead of pure bring-your-own-key.

**Why this order and not earlier:** every v2 item either (a) depends on infrastructure the MVP had to prove first (live-activity rendering, hotkey system), (b) requires its own dedicated technical spike that would have blown the v1 deadline if bundled in (multi-display), or (c) carries enough engineering risk (notifications HUD's per-app API reverse-engineering) that shipping it before the core product is stable would repeat the exact "grew scope, broke stability" pattern documented for NotchNook, Boring Notch, and Alcove.

---

## 3. V3 / Long-Term Vision (2–3 years, if MVP + V2 succeed)

**From single-device utility to a personal-context layer.** The notch HUD becomes the persistent, ambient interface to a user's entire digital context — notifications, AI actions, live activity, and quick actions converge into one coherent surface rather than feeling like separate bolted-on features.

**Directional bets, not committed scope:**
- **Context-aware automation**: the Tier-3 "focus/notification auto-suppression tied to context" item matures into full context-sensing (recording starts → auto-arm streaming mode; calendar shows a meeting → auto-mute chat noise) — the auto half of what v1/v2's manual controls started.
- **AI actions become agentic, not just one-shot**: multi-step actions (e.g., "watch this build, summarize the failure, draft a Slack message to the channel") replacing the v1/v2 fixed/custom-but-still-single-shot action model. This is the natural extension of the Tier-1 AI gap once the category has had time to mature and competitors (and possibly Apple) have started to respond.
- **Team/B2B tier**: the competitor research flags this as entirely unclaimed territory — shared quick-actions, org-wide settings sync, team notification routing. Only viable once the consumer product has enough volume/brand to credibly sell into teams; premature before that.
- **Platform-risk hedge**: if Apple ships native Dynamic-Island-style functionality (the single biggest threat identified in the SWOT), V3 positioning shifts from "replace what macOS lacks" toward "power-user layer on top of what Apple ships" — analogous to how Alfred/Raycast survived Spotlight's existence by being deeper, not by being first. This requires the AI-actions and automation depth bets above to already be real differentiators by the time that shift is needed, which is why they're seeded in V2/V3 rather than left for a reactive scramble.
- **Cross-device vision** (directional only, not a commitment): if Apple's notch/Dynamic-Island design language ever extends meaningfully to iPad or vision products, evaluate whether the core engine's positioning is portable — explicitly not promised, since the locked architecture decision is Mac-hardware-specific by design and re-opening that question is out of scope for this document.

---

## 4. Virality, Retention, and Revenue Mechanics — Named Explicitly

**Retention (daily-habit lock-in) — MVP is strong here:**
- Media controls and the calendar/battery widget are touched multiple times a day with zero setup cost — classic ambient-utility retention, the same mechanic that makes Bartender/Stats.app sticky.
- AI Quick Actions, if the hotkey loop is fast enough, becomes a daily-multiple-times habit the moment a user replaces even one open-tab-paste-wait-copy cycle with it — the persona research's own data (12 context-switches for one blog post; ~90 min/day saved per team via Raycast AI commands) shows this habit form is real and large when it lands.
- Zero-CPU-overhead is retention by *absence of friction* — it's the reason competitors' users are currently migrating away from feature-richer-but-heavier apps. It retains by not giving anyone a reason to leave.

**Virality ("show this to a friend" moment) — be honest: MVP is weak here, and that's a real finding, not a hidden gap.**
- The one plausible virality moment in MVP is **AI Quick Actions** — a hotkey-to-notch-card AI result is visually surprising and demoable in three seconds ("watch this") in a way media controls or a calendar widget never will be. It is the only MVP feature with even a credible shot at organic show-a-friend sharing, and it's a real but modest shot: it's a productivity feature, not an inherently shareable visual artifact.
- Everything else in MVP (media controls, calendar, battery, file shelf) is useful-but-invisible-to-an-observer — none of it produces a moment a user would screen-record or screenshot unprompted.
- **The honest gap:** the strongest virality candidate in the entire roadmap — a unified, visually rich notifications HUD with live-activity animation — is a v2 item, deliberately, because it's also the highest technical-risk item. This means MVP's growth plan cannot lean on product-led virality; it has to lean on the launch-channel plan already identified in the research (Product Hunt, MacRumors comparison threads, the open Reddit/YouTube lane no competitor has claimed) rather than expecting the app itself to spread peer-to-peer pre-v2. This should be treated as a launch-plan input, not papered over.

**Revenue:**
- The category's $15–25 one-time ceiling is, per the competitor SWOT, low ARPU for a $500K-backed effort. AI Quick Actions is the only MVP feature with a credible path to pricing *above* that ceiling (bring-your-own-key in v1 avoids per-call cost exposure; a v2 hosted/metered tier is the natural upsell once usage data justifies it) — it is simultaneously the delight feature, the differentiation feature, and the revenue-model escape hatch from a commoditized price band. No other MVP feature carries revenue weight on its own; they are retention/parity infrastructure that makes the AI feature (and eventually the v2 notifications HUD) worth paying for at all.

---

## 5. Sequencing Logic

**Why this order, given the locked native-Swift architecture and the spike's actual (not assumed) status:**

1. **Proven-first, ambitious-second.** The spike confirms the notch-overlay mechanism works on the internal display, with a real bug already found and fixed (`isFloatingPanel = true` resetting `.level`). It does *not* yet confirm fullscreen-overlay behavior or multi-display correctness. MVP scope was drawn at exactly the line of what's proven; multi-display — the single most-requested differentiation feature — is pushed to v2 specifically because committing it to a v1 deadline means building the category's hardest, most-failed feature on top of an unvalidated foundation, which is the precise mechanism by which Alcove and NotchNook accumulated their worst bugs.
2. **Shared infrastructure before features that need it.** AI Quick Actions' hotkey system is the same mechanism a future general quick-action launcher needs; a v1 "live activity" rendering primitive (media controls, file shelf) is what v2's notifications HUD and task-progress features will extend. Building narrow-but-correct versions of this infrastructure in MVP means v2 features are additive, not foundational rewrites.
3. **Engineering risk gates timeline, not just demand.** Tier-1 demand ranked notifications HUD #2 and multi-display #3 — both above where they land in this plan. They're sequenced into v2 anyway because both carry the highest technical risk in the entire roadmap (per-app private notification APIs; unvalidated `safeAreaInsets` behavior on external displays), and an MVP deadline is the wrong place to absorb unbounded integration risk. AI Quick Actions, ranked #1, ships in MVP precisely because its technical risk is low (clipboard read + HTTP call + hotkey, all proven patterns) relative to its demand and differentiation value — it's the rare case where the highest-demand item is also the lowest-risk item, which is exactly why it's the MVP centerpiece.
4. **Trust and efficiency are architectural decisions, not features, so they're decided now or never.** Zero-CPU overhead and the update-resilience commitment can't be retrofitted cheaply (see NotchNook's 2-year unresolved drain complaint) — they have to be a day-one constraint on every other decision, which is why they're framed as engineering principles governing MVP rather than line items competing for MVP space.
5. **Parity before differentiation, but only the cheap parity.** Media controls, calendar, battery status, and the drag-drop file shelf are table-stakes with no differentiation value, but they're included in MVP because they're cheap (proven patterns, no new system-integration risk) and their *absence* would sink the Product Hunt/review-site first impression the entire go-to-market plan depends on. The lesson from the cuts above is not "ship only differentiators" — it's "ship the cheap parity, defer the expensive differentiation until its technical risk is retired."

---

## Sources

Built from and consistent with:
- `docs/architecture/tech-stack-decision.md`
- `docs/research/competitor-analysis.md`
- `docs/research/user-personas.md`
- `Spikes/WindowLevelSpike/Sources/WindowLevelSpike/AppDelegate.swift` (source of truth for what is and is not technically proven — directly determined the multi-display MVP cut)
