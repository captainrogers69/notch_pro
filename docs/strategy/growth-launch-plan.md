# Notch Pro — Growth Strategy + 90-Day Launch Plan

*Phase 9 of the Notch Pro roadmap. Builds on `docs/strategy/product-strategy.md` (MVP scope), `docs/strategy/monetization-strategy.md` ($22 one-time Pro), `docs/strategy/distribution-strategy.md` (direct-only, no paid acquisition), and `docs/research/competitor-analysis.md` (21-app landscape, 5 unclaimed gaps). All distribution and pricing decisions are locked — this document is purely the launch execution layer on top of them.*

---

## 1. Positioning + Messaging

### Single sentence
**"The notch app that actually respects your Mac — near-zero idle CPU, AI Quick Actions, and a design that doesn't fight your OS."**

### Why this framing wins
The competitive research identified three unifying frustrations across the entire notch-app category:
1. **Resource drain** — NotchNook/Boring Notch have documented, multi-year-unresolved battery drain complaints. This is the primary reason users switch.
2. **Broken on external monitors** — the single most-requested differentiation claim in the category; zero apps have solved it cleanly.
3. **No AI integration** — only 2 weak attempts across 21 competitors; the #1 demand item with zero credible competition.

Notch Pro's messaging leads with (1) and (3) at launch — those are MVP-proven. (2) is a v2 claim; do not promise it at v1 launch, ever.

### What to say vs. not say

| Say | Don't say |
|---|---|
| "Near-zero idle CPU — tested, not claimed" | "Lightweight" (every app claims this) |
| "AI Quick Actions built in — bring your own key, nothing leaves your device" | "AI-powered" (meaningless in 2025) |
| "$22 once. No subscription." | "Affordable" |
| "Works with Claude and OpenAI" | "Supports multiple AI providers" |
| "Fixed what NotchNook couldn't" (only in Reddit/HN, not on homepage) | Avoid naming competitors in owned channels — surfaces them to new audiences |

### ICP — who buys first

**Primary:** Mac power users / developers already using a notch app but frustrated with resource drain. They know the category, they're actively dissatisfied, they don't need to be convinced the concept has value. This is the high-conversion cohort at launch — they're one frustration away from switching.

**Secondary:** AI-tool-adjacent users (Raycast/Alfred power users, people who use Claude/GPT daily) who don't currently use a notch app but would if it had a hotkey-to-clipboard AI shortcut. They'll find Notch Pro via AI-adjacent Reddit threads, not Mac-app threads — message for them differently.

**Not the primary target at v1:** general Mac users who don't know notch apps exist. Educating a market is expensive and slow; capturing frustrated switchers is fast and cheap.

---

## 2. ORB Channel Map

### Owned (build from scratch — no existing audience)

| Channel | Tactic | When to build | Goal |
|---|---|---|---|
| Waitlist landing page | Email capture with social proof hook ("join 400+ on the waitlist") | 8 weeks pre-launch | 500+ emails before launch day |
| Email list | Launch-day announcement + early-bird pricing ($17 instead of $22 for first 72h) | Built from waitlist | Convert 15–25% of waitlist to purchases |
| Blog / changelog | 2 posts pre-launch: "Why notch apps drain your battery" (SEO + HN bait), "How we built AI Quick Actions without storing your data" | 4 weeks pre-launch | Credibility + search footprint |
| notchpro.app landing page | Real screenshots, GIF of hotkey → AI card, Activity Monitor GIF showing 0% CPU, comparison table vs. NotchNook/Boring Notch | Live 6 weeks pre-launch | Primary conversion destination |

**Early-bird pricing rationale:** creates genuine urgency for waitlist → buyer conversion without a permanent discount. $5 off for 72h is financially trivial ($5 × 200 purchases = $1K cost vs. 200 email-validated engaged buyers). Do not extend the window; kill it on time.

### Rented (organic, no paid spend)

| Platform | Angle | Format | Cadence |
|---|---|---|---|
| Twitter/X | "Building in public" — 1-2 posts/week during development; Activity Monitor screenshots; dev discoveries like the `isFloatingPanel` window-level bug | Short threads + screen recordings | Weekly during build, daily launch week |
| Reddit r/macapps | Genuine launch post: "We built Notch Pro — here's the Activity Monitor comparison with NotchNook" | Link post with real data | Launch day only (one post; multiple threads = ban) |
| Reddit r/mac, r/MacOS | Same post cross-posted same day | Link post | Launch day only |
| Hacker News Show HN | "Show HN: Notch Pro — notch app with AI Quick Actions and near-zero idle CPU" | Show HN thread | Launch day (title matters — lead with the concrete claim, not branding) |
| YouTube Shorts / TikTok | 30-second screen recording: hotkey pressed → AI result appears in notch card → "that's it." No narration needed. | Short-form video | 1-2 clips pre-launch, 1 on launch day |

**Reddit strategy note:** power users in r/macapps know every notch app and actively compare them. The framing that works is "here's the Activity Monitor comparison" — real data, not marketing language. Being founder-transparent (say you built it) converts better than a stealth drop in this community. Being caught as a stealth marketer is a permanent reputation problem.

### Borrowed (other people's audiences — requires relationship work 4+ weeks pre-launch)

| Partner | Audience fit | Ask | Timing |
|---|---|---|---|
| **MacStories / Federico Viticci** | Apple power users, premium Mac software buyers — exact ICP | Review coverage or mention in a weekly roundup | DM/email 6 weeks out with a beta build; no cold press-release pitches |
| **WWDC/Mac YouTube creators** (9to5Mac, iMore, MacRumors YouTube, Snazzy Labs) | Broad Mac audience, specifically reviews of utility apps | Demo video or brief mention | Reach out 4 weeks out with a demo build |
| **Raycast / Alfred communities** (Discord, forums) | AI-tool-adjacent ICP — heavy hotkey users, exactly who needs AI Quick Actions | Organic post in community (as founder, transparent) + offer beta codes | 3 weeks pre-launch |
| **Hacker News / Indie Hackers community** | Developers, makers — will find the technical transparency ("here's why we chose Carbon over CGEventTap") compelling | Write a genuine technical post, not a product pitch | 4 weeks pre-launch |
| **Setapp newsletter / Cult of Mac** | Lower priority at v1 (Setapp distribution deferred); Cult of Mac has high reach but low conversion for utility apps | Secondary — pursue post-launch if bandwidth allows | Post-launch only |
| **Product Hunt** | Hunters who upvote daily tools; reach is broad but conversion is highest for tools that demo visually in under 10 seconds | Full PH launch (see §4) | Launch day — this is the primary borrowed channel |

---

## 3. Pre-Launch Checklist (T-8 weeks to T-0)

### T-8 weeks — Foundation

- [ ] Register domain (notchpro.app or similar), basic landing page live with email capture
- [ ] Set up email list (ConvertKit / Beehiiv — pick one, don't overthink it)
- [ ] Create Twitter/X account if not already building in public
- [ ] Begin "building in public" posting — no product pitch, just honest development updates
- [ ] Write first blog post: "Why notch apps drain your battery (and what we're doing about it)" — publish 4 weeks pre-launch for SEO crawl time

### T-6 weeks — Borrowed channel outreach begins

- [ ] Identify 5–8 target YouTube creators / writers; find their DM/email
- [ ] Build a demo build (doesn't need to be feature-complete — AI Quick Actions + Activity Monitor GIF are enough)
- [ ] Reach out to MacStories with demo build: short, honest pitch, no press release
- [ ] Begin Product Hunt prep: create PH account, engage with community (upvote/comment genuinely) for 2+ weeks before launch to avoid looking like a launch-day account

### T-4 weeks — Assets + community

- [ ] Landing page fully built: real screenshots, Activity Monitor comparison, pricing, FAQ
- [ ] GIF/video of AI Quick Actions (hotkey → notch card → result) — this is the conversion asset; get it right
- [ ] Write second blog post: "How we built AI Quick Actions without storing your data" (privacy-forward angle)
- [ ] Post in Raycast/Alfred communities as founder: "building something you might find interesting, here's a beta invite"
- [ ] Waitlist should be approaching 200–300 by this point; if not, increase "building in public" content frequency
- [ ] Prep Product Hunt listing: tagline, description, first comment (founder story), gallery assets

### T-2 weeks — Lock and load

- [ ] Product Hunt hunter secured (an existing PH power user with 500+ followers willing to hunt the product; cold DM is fine — hunters like interesting products)
- [ ] Beta build distributed to 20–50 real users (not friends/family — use r/macapps beta request post or TestFlight invite in communities)
- [ ] Collect 5–10 testimonials from beta users; shortest, most concrete ones go on landing page
- [ ] Email announcement drafted, reviewed
- [ ] Confirm App Store is NOT the distribution channel — double-check notarization pipeline is working
- [ ] Idle perf gate script (`scripts/idle-perf-gate.sh`) passing on release candidate

### T-1 week — Final prep

- [ ] Crash-free rate: 99.5% minimum on beta cohort, 99.0% hard floor
- [ ] All dSYM uploads verified
- [ ] Launch day communication plan: who posts what, in what order, at what time
- [ ] Prepare Reddit posts (don't post until launch day — pre-drafting prevents typos under pressure)
- [ ] Prepare Show HN post (same)
- [ ] Set up Paddle/Gumroad/LemonSqueezy payment processor; test real purchase flow end to end
- [ ] Confirm early-bird pricing window: $17 for 72 hours post-launch, then $22 permanently

### T-0 — Launch day (see §5)

---

## 4. Product Hunt Strategy

Product Hunt is the highest-leverage borrowed channel for this product. It has real decision-making weight among the Mac power-user / developer ICP, and the category (macOS utilities) has historically performed well on PH. A strong launch day (#1–3 Product of the Day) generates lasting SEO authority and gets picked up by Mac-focused roundup sites.

### What makes a notch app win on PH

1. **Visual demo that works in the first 3 seconds.** The gallery thumbnail and first GIF must show the AI Quick Actions hotkey → result flow. Browser-tab competition on PH is brutal; the app must be self-explanatory before anyone reads the description.
2. **A strong first comment from the founder.** Not marketing copy — an honest origin story. "I switched from NotchNook after the third time it drained my battery overnight. Here's what we actually fixed and why." PH users respond to founder authenticity, not product launch templates.
3. **Hunter with real reach.** Not required, but a hunter with 500+ followers who posts in the morning (PST) significantly improves initial upvote velocity, which drives the algorithm.
4. **Community engagement on launch day.** The founder should be in the comments all day, answering every question, even critical ones. PH upvotes correlate strongly with founder responsiveness. Block your calendar; this is the most time-intensive 12 hours of the launch.

### PH timeline

| When | Action |
|---|---|
| T-6 weeks | Create PH account; engage genuinely with other products daily (2–3 min/day) |
| T-3 weeks | DM 3–5 PH hunters; short pitch, attach demo GIF |
| T-2 weeks | Hunter confirmed; share full listing draft for feedback |
| T-1 week | Final gallery assets (1200×800px screenshots + GIF); tagline locked |
| T-1 day | Coordinate hunter post timing: 12:01 AM PST for maximum 24h window |
| Launch day | Founder in comments from 8AM PST through 10PM; respond to every comment within 1 hour |

### PH listing copy

**Tagline (≤60 chars):** `AI Quick Actions in your notch. Near-zero CPU. $22 once.`

**Description (≤260 chars):** `Notch Pro turns your Mac's notch into a live AI shortcut. Press a hotkey, get a summary/fix/translation right in the notch — using your own API key. Idle CPU: effectively 0%. No subscription. No data leaves your device.`

**First comment (founder):** Write this honestly — the real story of switching from a competitor, the specific battery drain that triggered the build, the window-level bug found and fixed in the spike, why BYOK was the right privacy call. 200–300 words. Authentic > polished.

---

## 5. Launch Day Playbook

Launch day is a time-boxed execution sprint. No new decisions get made on launch day — everything is pre-drafted.

### Timeline (PST)

| Time | Action | Owner |
|---|---|---|
| 12:01 AM | PH hunter posts the product | Hunter (coordinated) |
| 8:00 AM | Founder online; begin responding to PH comments | Founder |
| 8:30 AM | Send launch email to waitlist: subject "Notch Pro is live — $17 for 72 hours" | Founder |
| 9:00 AM | Post on Twitter/X: launch thread (GIF + key claims + link) | Founder |
| 9:30 AM | Post on Reddit r/macapps | Founder |
| 10:00 AM | Cross-post to r/mac, r/MacOS | Founder |
| 10:30 AM | Post Show HN: "Show HN: Notch Pro..." | Founder |
| 11:00 AM | Post YouTube Short (pre-recorded: hotkey → AI result, 30 sec) | Founder |
| 12:00 PM | Check PH rank; if top 5, post a "thank you" update comment on PH | Founder |
| 2:00 PM | Reply to all HN comments | Founder |
| 5:00 PM | Check early-bird conversion rate; if below 10%, post a Reddit comment reminder in existing thread (not a new post) | Founder |
| 8:00 PM | Final PH comment sweep; thank top commenters | Founder |
| 10:00 PM | Day wrap: tweet "Day 1 numbers" (honest — how many downloads, PH rank, a surprising beta piece of feedback) | Founder |

### What to monitor (real-time)
- PH upvote rank — check hourly
- Email open rate + click-through to purchase
- Paddle/payment processor: live purchase count
- Sentry: crash-free rate on new installs (first production users are stress test)
- `sessionResourceAnomaly` rate in TelemetryDeck — if it spikes above 2%, investigate before more users install

### What to ignore on launch day
- Haters / hostile Reddit comments (unless a genuine bug is reported — then respond fast and honestly)
- Feature requests (save for a post-launch document, respond "roadmap — watch v2")
- Competitor mentions ("you're just like NotchNook" — correct factually, move on)

---

## 6. Post-Launch 30-Day Momentum Plan

Most products die in the silence after launch day. The post-launch window is where sustainable growth either gets built or doesn't.

### Week 1 (Days 1–7)
- [ ] Send "Day 1 recap" email to entire waitlist (buyers + non-buyers): PH rank, honest sales number if comfortable, one piece of user feedback that surprised you. Non-buyers who haven't bought yet need a reason; a real story is better than another discount.
- [ ] Post a "what we learned on launch day" thread on Twitter/X (engagement is high in this window)
- [ ] Respond to every App Store/Gumroad review, every DM, every email. The founder doing support personally in week 1 is a retention and virality accelerator.
- [ ] Close early-bird pricing exactly on schedule (72 hours) — no extension, no exception. Credibility is worth more than 5 extra sales.

### Week 2–3 (Days 8–21)
- [ ] Write comparison page: "Notch Pro vs. NotchNook vs. Boring Notch" — factual, data-backed, Activity Monitor screenshots. This is the highest-SEO-value page you can create; people search this exact query before buying.
- [ ] Reach out to any YouTubers / writers who didn't respond pre-launch with a "it launched, here's a license key" message — some will cover it post-launch when the product is real and reviews exist
- [ ] Post a "Week 2 build update" — what v2 will include, why notifications HUD and multi-display were cut from v1. Transparency about the roadmap builds trust.
- [ ] If any user posts a screenshot / tweet about the app organically, retweet/reply immediately — amplifying organic signal is higher leverage than creating new content.

### Week 3–4 (Days 22–30)
- [ ] "30-day retrospective" email + post: real metrics (installs, conversion rate, crash-free rate, most-used AI action type from telemetry aggregate). This content format performs well on HN/Indie Hackers and generates inbound links.
- [ ] Identify the top 3 feature requests from user feedback — post on Twitter/X: "You asked. V2 includes [X], [Y], [Z]. Building now."
- [ ] Start macOS comparison thread participation: find active r/macapps threads where users ask "best notch app?" and contribute genuinely (not spam — be the knowledgeable builder, not the marketer).
- [ ] First SEO check: which search terms are driving organic traffic to notchpro.app? Double down on any that are converting.

---

## 7. 90-Day Timeline

| Phase | Weeks | Focus | North Star Metric |
|---|---|---|---|
| **Build + Beta** | Week 1–12 (implementation phase) | Complete MVP, internal testing, idle-perf gate passing | Crash-free ≥99.5% in beta |
| **Pre-Launch** | T-8 to T-2 | Waitlist, borrowed-channel outreach, assets | 500 waitlist emails |
| **Launch** | T-1 to T+1 | PH, Reddit, HN, email blast | PH top 5 Product of the Day |
| **Post-Launch Momentum** | T+1 to T+30 | Conversion, comparison page, community | 200 purchases in first 30 days |
| **Growth Flywheel** | T+30 to T+90 | SEO, comparison content, v2 drumbeat | 500 purchases total; 10% organic search traffic |

### Revenue targets (conservative)

| Milestone | Revenue | Notes |
|---|---|---|
| Launch week (early-bird) | $3,400 | 200 purchases × $17 |
| Month 1 | $5,500 | +125 purchases × $22 |
| Month 3 | $11,000 | +250 additional (SEO + word of mouth) |
| 6 months | $22,000 | +500 additional; v2 announcement drives spike |

These are deliberately conservative — they assume no viral moment, no major press pickup, and no YouTuber feature. A single MacStories mention or a top-3 PH finish can 3-5× these numbers. Build to the conservative case; let upside be upside.

---

## 8. What This Plan Cannot Do (Honest Gaps)

**Virality is weak at v1 — stated clearly in the product strategy, carried forward here.**
- AI Quick Actions is the only MVP feature with even a credible show-a-friend moment.
- The notifications HUD (strongest virality candidate) is a v2 item.
- This means launch growth is driven by launch-day channel execution (PH, HN, Reddit) and post-launch SEO/comparison content — not by the product spreading peer-to-peer on its own.
- **Implication for expectations:** first-30-days revenue is bounded by the size of the audience reached on launch day. There's no organic compounding effect until v2's notifications HUD ships and becomes the shareable moment. Plan the business accordingly.

**No existing email list.**
- Building from zero means the waitlist is built entirely from rented/borrowed channels — there's no existing owned audience to activate. This makes the pre-launch waitlist work non-optional; skipping it means launch day reaches only the PH/Reddit audience with no warm email cohort to convert.

**Paid acquisition ruled out.**
- The research decision stands. This plan is 100% organic. If the 90-day numbers are significantly below the conservative targets above, the first lever to pull is MacStories/YouTube outreach (borrowed channel), not paid ads. The CAC evidence for this category is too negative to override on a hunch.

---

## 9. Success Metrics

| Metric | Target | Why it matters |
|---|---|---|
| Waitlist emails pre-launch | 500 | Baseline for launch-day email conversion |
| PH rank on launch day | Top 5 Product of the Day | SEO authority + press pickup threshold |
| Crash-free rate at launch | ≥99.5% | CI gate + trust signal |
| `sessionResourceAnomaly` rate | <2% of sessions | Early-warning for NotchNook-style efficiency rot |
| Email → purchase conversion | 15–25% | Validates ICP + pricing |
| Total purchases — month 1 | 200+ | Sustainable direction; 200 × $22 = $4,400 |
| Organic search traffic — month 3 | 10% of total traffic | SEO comparison pages taking hold |

---

## Sources

- `docs/strategy/product-strategy.md` — MVP scope, virality honest-gap acknowledgment
- `docs/strategy/monetization-strategy.md` — $22 one-time, early-bird rationale, paid acquisition ruled out
- `docs/strategy/distribution-strategy.md` — direct-only, Setapp deferred, launch channels
- `docs/research/competitor-analysis.md` — 21-app landscape, NotchNook drain complaints, MacStories/MacRumors as primary review channels
- `docs/research/user-personas.md` — ICP definition, r/macapps community, AI-tool-adjacent segment
- `docs/production/production-readiness.md` — launch-gate metrics (crash-free, idle CPU), sessionResourceAnomaly event
