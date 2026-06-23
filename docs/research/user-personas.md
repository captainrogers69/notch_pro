# User Personas & Feature Demand Ranking — Notch Pro

Researched via sourced web search (three parallel passes, 2026) across 7 personas named in the brief. Every claim below is grounded in a real forum thread, GitHub issue, survey, or product page — not invented. Where evidence was indirect, it's marked as a reasoned inference rather than fact. Builds directly on [competitor-analysis.md](competitor-analysis.md)'s market gaps.

## Developers

- **JTBD:** Monitor CI/CD pipeline + long builds without context-switching; quick terminal/CLI access; manage multi-monitor docked setups; keyboard-driven everything.
- **Pain points:** Menu bar overflow from dev tool icons (CI monitors, VPN, language managers) gets hidden behind the notch with no overflow indicator; multi-display bugs (notch misplacement, scaling glitches) widely reported on Hacker News and BetterDisplay/BetterTouchTool communities; battery drain from existing notch apps (NotchNook 3–5%/hr, Boring Notch 10–15% faster with visualizer) is a dealbreaker for a dev persona already running Docker/VMs.
- **Existing workarounds:** Menu-bar stack of BuildBar/CCMenu/McPiper (CI status) + Stats.app (system monitor) + Bartender (overflow) + tmux multi-pane layouts + Raycast/Alfred hotkeys + AltTab for window switching.
- **Desired outcomes:** CI/build status at a glance in the notch; keyboard-driven quick actions (Raycast-style, but notch-resident); zero CPU/battery overhead (non-negotiable, not a nice-to-have); correct multi-display behavior. QuakeNotch (CLI progress + terminal in notch) is the only competitor targeting this persona at all, and it's narrow.

## Power users

- **JTBD:** Consolidate notifications from Slack/Discord/WhatsApp/email into one surface; maintain a "hot files" shelf for active work; persistent visibility into live activities (downloads, deliveries, media) without opening the source app; keyboard-driven quick actions.
- **Pain points:** No unified notification surface exists — power users run 4-5 messaging apps and explicitly use consolidators (Franz, Beeper, Ferdium) to cope; macOS has no native quick-action launcher (forcing paid Alfred $69 / Raycast $150/yr); fragmented window/workspace management (Rectangle + AeroSpace + DockFlow stacked together just to approximate "professional" window handling).
- **Existing workarounds:** All-in-one messengers, Dropover/Yoink file shelves, Raycast/Alfred, Rectangle/AeroSpace, AltTab, Bartender Pro's "Top Shelf" (literally repurposes the notch for menu-bar overflow already).
- **Desired outcomes:** Unified notifications HUD (the single most-repeated request across this whole research effort — explicitly declined by MediaMate, requested on Alcove, delivered by no one); notch-resident file shelf; quick-action buttons; AI actions that learn usage patterns (explicitly flagged as wide-open whitespace).

## Designers

- **JTBD:** Run Figma + browser references + Slack simultaneously without losing window state; sample colors and get hex values into the clipboard fast; drag-and-drop asset handoff between Figma and Slack/email/folders; keep a brief or palette visible during fullscreen design work.
- **Pain points:** macOS fullscreen isolates the app, hiding all reference material — there's no native always-on-top, and Apple shows no sign of fixing this (Apple Discussions threads asking for it go unanswered); notification interruptions during deep work require manual Focus configuration; menu bar fills with design-tool icons, pushing Slack/system status out of view.
- **Existing workarounds:** Stage Manager / workspace managers to group app sets; clipboard managers (Clipy) + dedicated color pickers (ColorSlurp, Sip) in the menu bar; Yoink/Dropover for asset staging; CleanShot X for feedback screenshots.
- **Desired outcomes:** A floating reference panel (palette/brief/Slack thread) that persists without breaking fullscreen Figma — directly addresses the fullscreen-isolation pain point; unified notifications HUD scoped to just comments/Slack (not system noise); one-click color-sample quick action; drag-drop file shelf (already requested by name in a Boring Notch GitHub issue).

## Content creators

- **JTBD:** Track render/export progress (Final Cut/DaVinci) without keeping the editor focused; see OBS recording/streaming status (bitrate, dropped frames) without alt-tabbing; manage color grading across internal + external monitors; guarantee notification silence during recording/streaming.
- **Pain points:** External-display handling is broken across the *entire* competitor category (NotchNook doesn't work on external displays at all; Alcove has 16"-resolution alignment bugs) — directly blocks this persona's standard dual-monitor grading setup; battery drain limits mobile editing sessions; Focus mode is binary and notifications can still leak into a stream/recording (real complaints on OBS forums); no persistent render-progress surface exists outside the NLE's own window.
- **Existing workarounds:** OBS-HUD (third-party standalone status monitor — proof creators already want exactly this, just not notch-integrated), manual Focus-mode toggling before every session, Stage Manager/workspace managers for multi-window layouts, Yoink/Dropover for export staging.
- **Desired outcomes:** Persistent render/export progress in the notch; live OBS recording indicator; multi-display correctness as a category-first differentiator; one-click "arm streaming session" that auto-silences notifications; zero-CPU-idle guarantee (explicitly why creators already gravitate to Notchy/DynamicHorizon/Seam over richer-but-heavier competitors).

## Students

- **JTBD:** Structure study time with Pomodoro/focus timers; track assignment deadlines without opening a full calendar/task app; quick-capture notes.
- **Pain points:** Documented research (Carnegie Mellon) shows tab/notification overload triggers measurable stress and ~23 minutes to refocus after an interruption; macOS Focus mode is all-or-nothing — can't silence Slack/email while staying aware of an actual deadline.
- **Existing workarounds:** Pomodoro apps (Session, Flow) with Calendar/Slack integration; distraction blockers (HeyFocus, Chronoid); Spaces-per-course and Safari Tab Groups to contain clutter (workaround still requires manual switching).
- **Desired outcomes (reasoned inference, no direct "students want a notch app" evidence found):** Glanceable deadline/exam countdown during a focus session without opening Calendar; selective notification muting (deadlines visible, Slack/email silent) that today requires manually configuring Focus Filters.

## Remote workers

- **JTBD:** Know they're in/near a meeting without alt-tabbing; see Slack/Zoom/email status without context-switching; join a call with one click instead of hunting for a link.
- **Pain points:** Workers context-switch roughly 1,200 times/day per cited research; ~23-minute refocus cost after interruption; 60–95% of remote workers report video-meeting fatigue; no single notification hub spans Slack + Zoom + email + calendar today.
- **Existing workarounds:** Raycast (50% of developers use it specifically for quick command/Zoom/Slack access per a 2026 dev survey) with Zoom/Slack integrations; Calendar→Slack status automation (Clockwise, native integrations); AltTab for window switching.
- **Desired outcomes:** "Meeting in 5 min" HUD alert with one-click join; unified unread-count badge across Slack/email/Zoom for fast triage; a non-binary "in a meeting" mode that silences chat noise but still surfaces genuinely urgent alerts.

## AI power users

- **JTBD:** Send clipboard text/code to an AI model and get a result back without opening a browser tab; switch between models (Claude for depth, ChatGPT for speed) without losing project context; run repeatable AI actions (summarize, fix grammar, explain error, translate) via hotkey.
- **Pain points:** The standard workflow is open tab → paste → wait → copy result → switch back — a writer reported 12 context-switches for a single blog post; switching models loses conversation history entirely, forcing manual context re-paste; ChatGPT's own global hotkey breaks if its menu-bar icon is disabled; Claude Pro's 45-message/5-hour limit forces new conversations that lose accumulated context.
- **Existing workarounds:** Raycast AI commands (50% of developers use Raycast specifically partly for this; one case study reports ~90 min/day saved per team); custom Chrome extensions built solely to avoid copy-paste friction; Claude's Memory feature (helps context loss but not the tab-switching itself).
- **Desired outcomes:** One-hotkey "summarize/analyze clipboard with model of choice" with the result returned in a notch-sized preview — eliminates 4–5 context-switches per task; 5–6 custom AI quick-action buttons resident in the notch; this is **the most uncontested gap found in the entire research effort** — only Perch and Notchable attempt AI in the whole 21-app category, both narrow/early.

## Cross-persona feature demand ranking

Ranked by how many of the 7 personas independently surfaced real demand, weighted toward gaps the competitor analysis already flagged as unclaimed.

**Tier 1 — broad demand + still a market gap (highest priority for MVP scoping):**
1. **AI quick actions** (clipboard→AI, hotkey-triggered summarize/explain/translate) — most intense demand of any single persona (AI users), credible secondary demand from developers/power users/remote workers, and the single most uncontested whitespace in the whole competitor set.
2. **Unified cross-app notifications HUD** — the most-repeated request across power users, designers, remote workers, content creators (as suppression, not just surfacing); explicitly undelivered category-wide.
3. **Correct multi-display behavior** — strong demand from developers and content creators specifically (both routinely dock to external monitors for work), and a universal competitor failure point.
4. **Zero CPU/battery overhead** — not a "feature" so much as a non-negotiable baseline; surfaced as a dealbreaker by developers and content creators, and is literally why users are migrating to Notchy/Seam/DynamicHorizon over richer incumbents.

**Tier 2 — real, sourced demand, narrower reach:**
5. **Live/persistent task progress** (builds, CI, renders, downloads) — strong for developers and content creators specifically; only one now-defunct competitor (Alcove) did this well.
6. **Quick-action launcher** (Raycast-style hotkey actions resident in the notch) — strong for developers, power users, AI users.
7. **Drag-and-drop file shelf** — strong demand (designers, content creators, power users) but already table-stakes/commoditized across 5+ competitors — expect this to be necessary for parity, not sufficient for differentiation.
8. **Meeting/calendar awareness with one-click join** — strong for remote workers, moderate for students as deadline-awareness variant.

**Tier 3 — persona-specific, good V2/V3 candidates:**
9. Focus/notification auto-suppression tied to context (recording starts, call starts, study session starts) — content creators, remote workers, students.
10. CLI/terminal/build integration — developers only, but QuakeNotch proves a dedicated niche will adopt a narrow tool for exactly this.
11. Color-picker/creative quick tools — designers only.

**Baseline table-stakes (must ship for parity, not differentiators):** media now-playing controls, basic calendar widget, battery/system status — every competitor profiled already has these; absence would be a credibility problem, presence alone wins nothing.

**Cross-cutting trust factor (not a feature, but came up as a precondition across multiple personas):** fast macOS-update compatibility turnaround. No competitor markets this, several personas (developers especially) cited update breakage as a direct reason to distrust/abandon a notch app.

This ranking feeds directly into the next phase: MVP / V2 / V3 scoping.
