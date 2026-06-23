# Notch Pro — Monetization Strategy

*Builds directly on the locked constraints: non-sandboxed/Developer-ID/direct-download distribution (Paddle or Gumroad as merchant of record, no StoreKit); tier-based (not key-equality) licensing already engineered to prevent a NotchNook-style trust failure; MVP feature set locked with AI Quick Actions as the sole gated, sole revenue-bearing feature; category pricing clustering at $15–25 one-time / $3/mo; Team/B2B explicitly directional-only for v1. Consistent with `docs/research/competitor-analysis.md`, `docs/research/user-personas.md`, `docs/strategy/product-strategy.md`, `docs/architecture/system-architecture.md`.*

---

## 1. Research: Real Benchmarks (Sourced, Confidence-Tagged)

### 1.1 Freemium-to-paid conversion (desktop/utility context)

| Benchmark | Value | Confidence | Source |
|---|---|---|---|
| Self-serve freemium (general SaaS/software) | 3–5% typical, 6–8% top performers | Medium — general software, not Mac-specific | [CrazyEgg](https://www.crazyegg.com/blog/free-to-paid-conversion-rate/), [Userpilot/daydream](https://www.withdaydream.com/library/insights/freemium-conversion-rate) |
| Freemium conversion, wide-range view | 1–10% | Medium — wide range reflects how context-dependent this is | [First Page Sage](https://firstpagesage.com/seo-blog/saas-freemium-conversion-rates/) |
| Free-trial-to-paid (not pure freemium) | 8–12% good, 15–25% great | Medium — trial ≠ freemium; cited because Notch Pro's offline-grace-period mechanism functions like a soft trial | [Ada Chen Rekhi](https://medium.com/ada-chen-rekhi/freemium-and-free-trial-conversion-benchmarks-9fab38d096da) |

**No Mac-utility-specific freemium benchmark exists publicly** — this category (Bartender, Ice, CleanShot X, the 21 notch competitors) is dominated by paid-upfront or paid-with-free-trial, not true freemium, so there isn't a clean reference class. **Working assumption for this document: 2–5% free-to-paid conversion**, anchored at the low end of the general SaaS freemium range, because Notch Pro's free tier is a fully-functional, non-crippled product (the locked MVP design explicitly keeps everything except AI Quick Actions free and unlimited) — that is a *weaker* upgrade pressure than typical freemium SaaS, which usually gates core usage volume, not just one bonus feature. This is a deliberate downward adjustment from the generic benchmark, not the benchmark itself — flagged as an assumption, not a fact.

### 1.2 CAC for indie/bootstrapped Mac apps via organic channels (Product Hunt, content, community)

| Finding | Value | Confidence | Source |
|---|---|---|---|
| Product Hunt launch-day conversion | ~1–3% typical, one outlier case 12.5% via community-first approach | Medium | [awesome-directories](https://awesome-directories.com/blog/indie-hackers-launch-strategy-guide-2025/) |
| Product Hunt founder satisfaction | 89% of surveyed PH founders said they wouldn't launch again | Medium | same source |
| Indie Hackers community engagement conversion | ~23% per engaged post (vs. 3.1%/launch on PH) | Medium — self-reported, single study | same source |
| Plausible Analytics PH vs. community comparison | PH: 2,399 visitors → 1.38% trial conversion. Indie Hackers: sustained 2,300+ monthly visitors → 24% trial conversion (17x) | Medium — single case study, B2B SaaS not Mac utility, but same organic-channel logic | same source |
| Paid Product Hunt ads | $5,000 spent, 250K impressions, 0.25% CTR, **0 paying customers** | High — direct, specific, cautionary | [Indie Hackers](https://www.indiehackers.com/post/we-spent-5000-on-a-product-hunt-ad-here-are-the-numbers-5d7a663cc5) |
| Mac indie launch-day downloads | ~1,000 downloads on launch day (one dev), downloads ~doubling in weeks after PH (another dev) | Low — anecdotal, two data points | [Swiftjective-C](https://swiftjectivec.com/On-Launching-Your-Indie-App-Part-2/) |
| Solo Mac developer ($300K/yr) | Organic search cited as the key durable channel, not launch spikes | Low-Medium — single AMA, no hard numbers disclosed | [Indie Hackers AMA — Oskar Groth/Sensei](https://www.indiehackers.com/post/i-grew-my-revenue-to-300-000-as-a-solo-indie-mac-developer-ama-c200c97cfc) |

**No clean, reported "$X CAC for a Mac utility via Product Hunt" figure exists publicly** — nobody in this exact category publishes that math, because the spend in these channels is overwhelmingly founder/team time, not a billed media-spend line item that produces a clean dollar figure. The most load-bearing real finding is qualitative but strong: **paid acquisition in this exact category has direct, documented evidence of failure** ($5K spent, zero customers) and **organic/community channels demonstrably outperform one-shot launch spikes by an order of magnitude** (17x in the cited case). This directly supports Section 5's CAC framing.

### 1.3 BYO-API-key vs. hosted/metered AI cost-to-serve

| Model | Input ($/M tokens) | Output ($/M tokens) | Confidence | Source |
|---|---|---|---|---|
| Claude Opus 4.8 | $5.00 | $25.00 | High | [Anthropic via CloudZero](https://www.cloudzero.com/blog/claude-api-pricing/) |
| Claude Sonnet 4.6 | $3.00 | $15.00 | High | same |
| **Claude Haiku 4.5** | **$1.00** | **$5.00** | High | [Anthropic](https://www.anthropic.com/claude/haiku), [CloudZero](https://www.cloudzero.com/blog/claude-api-pricing/) |
| GPT-4o-mini | $0.15 | $0.60 | High | [OpenAI official pricing](https://openai.com/api/pricing/) |
| Batch API discount (Anthropic) | -50% input/output | High | same |
| Prompt caching discount | up to -90% on repeat input | High | same |

**Cost-to-serve modeling for Notch Pro's fixed AI actions** (Summarize, Explain, Fix Grammar, Translate, Explain Error): these are short, single-shot, clipboard-sized inputs (typically a few hundred to low-thousands of tokens in, a few hundred tokens out) — not long-document or agentic multi-turn use. Using a **Haiku-class model** as the realistic v2 hosted-tier choice (cheapest model with acceptable quality for these tasks):

- Assume avg. request: ~800 input tokens + ~300 output tokens.
- Cost per request ≈ (800/1,000,000 × $1.00) + (300/1,000,000 × $5.00) = $0.0008 + $0.0015 = **~$0.0023/request** (under a quarter of a cent).
- A heavy user running 20 actions/day, 30 days/month = 600 requests/month ≈ **$1.38/month cost-to-serve**.
- A light user (5 actions/day) ≈ **$0.35/month**.

**This is the single most important number in this document for the model decision**: at Haiku-class pricing, the cost-to-serve of a *hosted* AI tier is small relative to a $3–8/month subscription price point — meaning a metered/hosted tier is plausibly viable on margin **if** usage stays in the "quick clipboard action" envelope the MVP scope deliberately constrains it to (4–6 fixed actions, not open-ended chat/agent use). The risk is tail users (someone pasting a 50-page PDF transcript through "Summarize" repeatedly) — without per-user rate-limiting or a token cap, a small percentage of heavy users could cost 10–50x the average, which is exactly the failure mode that turns a profitable metered tier into a loss-leader. **Confidence: Medium** — the per-token prices are High confidence (official vendor pricing), but the usage-pattern assumption (avg tokens/request, requests/month) is a reasoned estimate, not a benchmarked fact, because Notch Pro has no production usage data yet (it hasn't shipped).

### 1.4 Refund rates (relevant to one-time purchase risk)

| Finding | Value | Confidence | Source |
|---|---|---|---|
| General mobile app refunds | 2–5% normal, <2% excellent, >5% needs investigation | Medium | [Adapty](https://adapty.io/blog/refund-rate-metrics-and-benchmarking/) |
| Indie software/games (one-time purchase) | Higher than subscription; Steam indie median ~9.5%, avg ~10.8% | Low-Medium — gaming-specific, directionally relevant only | [GameDiscoverCo](https://gamedevreports.substack.com/p/gamediscoverco-steam-refunds-research) |

Used in Section 4's model as a **3–5% refund/chargeback assumption on one-time Pro purchases** — toward the low end of the general range, since Notch Pro is a utility with a clear, demoable value prop (not an impulse-buy game), but acknowledging the category precedent (Seam's explicit "48h trial + 14-day refund" policy) of generous refund terms as a trust-building norm in this exact competitor set.

### 1.5 Merchant-of-record fees (net revenue math)

| Provider | Fee | Confidence | Source |
|---|---|---|---|
| Paddle | 5% + $0.50/transaction | High | [Fungies.io 2026 guide](https://fungies.io/merchant-of-record-pricing-guide-2026/) |
| Gumroad | 10% flat | High | [Swell](https://www.swell.is/content/gumroad-pricing) |

At a ~$25 price point: Paddle nets ~$23.75, Gumroad nets ~$22.50. **Paddle is the better default for Notch Pro** given the gap widens favorably at this price point and Paddle's stronger built-in subscription/dunning tooling matters if the hybrid hosted-AI tier (Section 2) is built later.

---

## 2. Primary Model Recommendation: Hybrid — Free Core + Paid AI, with BYO-key as v1 and metered-hosted as a v2 upsell, not a v1 commitment

**This is not a hedge. It is the only model consistent with the constraint already locked into the architecture**: AI Quick Actions is the *only* feature with an ongoing cost-to-serve, and it is the *only* gated feature. Forcing a single pure model — pure one-time, pure subscription, or pure freemium-with-volume-gates — would require either (a) charging for features that cost nothing to serve (Pro core HUD, calendar, file shelf), which the product strategy doc already explicitly rejected as the wrong revenue lever, or (b) ignoring the cost-structure difference between BYO-key and hosted AI, which is the actual reason a hybrid is correct here and not just safe.

### Why not pure one-time purchase

- **For:** matches 100% of the category's serious paid competitors (DynamicLake, MediaMate, Alcove, NotchFlow's one-time option) and the documented buyer psychology ("instant purchase!" reviews) — this is the proven-converting model for this exact audience.
- **Against, specifically for Notch Pro:** a pure one-time purchase at category pricing ($15–25) caps ARPU at exactly the level the SWOT already flagged as the core monetization weakness for a $500K-backed effort. More critically: **a pure one-time model has no mechanism to recover AI's ongoing cost-to-serve if a v2 hosted tier is ever needed.** A user who paid once in 2026 for "AI Quick Actions, BYO key" has zero contractual or pricing relationship that supports later being asked to pay again for hosted inference — and the locked licensing architecture's entire reason for existing (tier-based, not key-equality, entitlement) is to make sure that user's v1 purchase keeps working *exactly as purchased* forever. Pure one-time purchase is right for the parts of the product that have zero ongoing cost; it is structurally the wrong shape for a feature whose cost structure might require a second pricing dimension later.

### Why not pure subscription

- **For:** recurring revenue is more attractive to a $500K investor than one-time purchase, and it's the natural fit if/when hosted AI ships (ongoing cost wants ongoing revenue).
- **Against, specifically for Notch Pro:** the competitor research is unambiguous that **subscription is the minority preference in this exact category** — only NotchNook and NotchFlow offer it, both as an *alternative* to a one-time option, never as the only option, at a thin $3/month that barely clears the cost of payment processing once Paddle/Gumroad fees are subtracted. Forcing subscription-only for a BYO-key feature (which has **zero ongoing cost to Notch Pro** since the user's own API key absorbs inference cost) means charging recurring revenue for something that costs the company nothing on a recurring basis — there's no cost-structure justification for a subscription on the BYO-key tier specifically, only a revenue-maximization one, and category precedent (NotchNook's $3/mo getting far less adoption than its $25 one-time option, per the competitor data) suggests this audience resists subscription for a feature that isn't itself metered.

### Why not pure freemium (in the "gate core usage" sense)

- **For:** freemium is the standard SaaS playbook and has the conversion benchmarks cited in Section 1.1.
- **Against, specifically for Notch Pro:** the MVP feature set was *already* explicitly designed so only AI Quick Actions is gated — "freemium" in the classic sense (limited free tier, paywall on core usage volume) was already rejected at the architecture level, because HUD core/media/calendar/file-shelf are retention infrastructure that the product strategy doc explicitly says "should never be held hostage by a license check." Re-introducing broad freemium gating now would contradict a decision already made for good reasons (avoiding the trust failure pattern named throughout the docs) and would not be "designing within the locked constraints" — it would be re-opening them.

### The actual recommendation, stated decisively

**Free tier:** the entire MVP feature set except AI Quick Actions — unlimited, no trial clock, no nagging. This is not a loss-leader funnel tactic; it is "retention/parity infrastructure" exactly as already designated, existing to make the app worth having installed at all (so the AI paywall has an audience to be shown to in the first place).

**Pro tier (v1): one-time purchase, BYO-API-key, unlocks AI Quick Actions.** This is the right shape for v1 specifically *because* BYO-key has zero ongoing cost to Notch Pro — there is no cost-structure reason to ask for recurring revenue on this tier, and one-time purchase is what this exact buyer (per 21 competitors' worth of pricing data) responds to.

**Pro+ / "Pro AI Cloud" tier (v2, not v1): metered-hosted-key subscription**, for users who don't want to manage their own Claude/OpenAI key. This is where subscription pricing becomes *justified*, not just preferred — because hosted inference is Notch Pro's recurring cost, a recurring price is the correct mechanism, and Section 1.3's Haiku-class cost math shows healthy margin is plausible at a $3–8/month price point **if usage is capped/rate-limited per the fixed-action scope already locked for v1/v2.** This is explicitly flagged in the product strategy doc itself ("a hosted/metered option as a revenue lever instead of pure bring-your-own-key" — v2) — this document is reaffirming, not inventing, that sequencing.

**This is the hybrid, and it is decisive**: ship BYO-key one-time in v1 because it's free to serve and matches proven category buying behavior; hold hosted-metered-subscription in reserve for v2 because it's the only shape that correctly prices an ongoing-cost feature, and shipping it before v1 usage data exists would be pricing a feature whose real-world token consumption pattern is currently an estimate, not a measurement — the same "don't build on an unvalidated foundation" discipline already applied to multi-display and the notifications HUD in the product strategy doc.

---

## 3. Tiers

| | **Free** | **Pro** | **Team** *(directional only — V3, not priced/built for v1)* |
|---|---|---|---|
| **Price** | $0 | **$22 one-time** (3 devices/key) | Not set. Directional range only: likely per-seat annual subscription, $8–15/seat/month is a reasoned placeholder anchored to the unclaimed-territory framing, not a researched figure — see below. |
| Notch HUD core (pill/island, expand-collapse) | Yes | Yes | Yes |
| Media now-playing controls | Yes | Yes | Yes |
| Read-only calendar widget | Yes | Yes | Yes + org calendar awareness (directional) |
| Battery/system status | Yes | Yes | Yes |
| Drag-drop file shelf | Yes | Yes | Yes + shared/team shelf (directional) |
| **AI Quick Actions** (Summarize, Explain, Fix Grammar, Translate, Explain Error) | **No — paywall nudge shown in the result card** | **Yes, BYO Claude/OpenAI key** | Yes + org-wide shared custom actions, org billing for hosted AI (directional) |
| Update channel | Stable | Stable + beta opt-in | Stable + beta opt-in |
| Support | Community | Email, priority | Dedicated (directional) |

### Pricing rationale: $22, not $15 and not $25

Anchored inside the $15–25 category ceiling, **deliberately not above it**, for a specific reason: AI Quick Actions is supposed to be the *escape hatch* from the ceiling, but the escape hatch in v1 is **BYO-key**, which means the user is already paying Anthropic or OpenAI directly for every action they run — Notch Pro charging *above*-ceiling pricing on top of a feature where the user also bears the ongoing marginal cost would be asking for premium pricing without delivering a premium cost-absorption benefit in return. That mismatch is exactly the kind of "charging more without the buyer feeling like they got more" pattern that produces the "should be built into the OS" backlash energy this category's reviews already show in the other direction (willingness to pay, but only when execution and value clearly line up). **$22 is positioned at the upper-middle of the cluster** — above MediaMate ($9.20, single-purpose) and DynamicLake/DynamicHorizon ($16.90, no AI), in line with Seam ($19.90) and just under NotchNook's one-time option ($25, but NotchNook is the 2-year-unresolved-battery-drain incumbent this product is explicitly positioned against). The real above-ceiling pricing move is reserved for v2's hosted tier (Section 2), where Notch Pro is selling something competitors don't have (managed AI infra) rather than asking buyers to pay a premium for a BYO-key wrapper.

**Why not freemium-style $0 Pro with ads, or a free trial window instead of a free tier:** already foreclosed by the locked architecture — the offline-grace-period/trial state machine exists, but the product strategy and licensing design treat the *non-AI* feature set as permanently free, not trial-limited. This document designs within that, it doesn't re-litigate it.

### Upgrade trigger — tied directly to the AI gating already built

Per `system-architecture.md` §9, the gate fires inside `AIActionEngine.handle(_ event: .aiActionRequested)`: if `LicenseManager.isAIActionsUnlocked == false`, it publishes `.aiResultReady(.failure(.licenseRequired))`, and `AIActionWidget` renders a paywall nudge **in the result card itself**, not as a separate modal interruption. This is the correct and only upgrade trigger moment, for a concrete reason: it fires at the exact point of *demonstrated intent* — the user has already pressed the hotkey, already selected clipboard content, already explicitly reached for the feature. This is the highest-intent paywall moment available anywhere in the product, categorically stronger than a generic "Upgrade to Pro" button sitting in Settings that nobody clicks without a reason. Concretely, the nudge should:

- Show **what the result would have looked like** structurally (the action name, e.g. "Summarize" — not a teaser of actual AI output, which would require calling the AI provider to render a partial result, defeating the gate) so the user understands precisely what they almost got.
- Offer **a single hotkey-equivalent trial run** (one free AI action, server-tracked by device ID, not by license key) — this matters because Section 1.1's conversion-rate research shows trial-conversion is meaningfully higher than blind freemium conversion (8–25% vs. 1–10%); giving one real free taste of the exact feature being sold, at the exact moment of intent, is a cheap, low-risk way to move Notch Pro's realistic conversion rate toward the higher end of that range rather than the low end.
- Link directly to the Paddle/Gumroad checkout, license key auto-applied on return (no manual key-copy step) — friction at this exact moment is the single highest-leverage place to remove it, since the user is already mid-action.

---

## 4. Revenue Potential — 12/24 Month Model

**All numbers below are explicit, assumption-driven estimates, not benchmarked facts — this category has no public per-app revenue data at this granularity (the competitor research itself notes most competitors don't disclose figures). Every input is named so the model can be re-run when real usage data exists.**

### Core assumptions (stated, not hidden)

| Assumption | Conservative | Base | Optimistic | Basis |
|---|---|---|---|---|
| Monthly organic installs (PH launch + MacRumors + Reddit/YouTube content, steady-state after month 2) | 800/mo | 2,500/mo | 6,000/mo | Anchored to the ~1,000-downloads-on-launch-day anecdote (§1.2) as a single-day spike, scaled down to a sustainable monthly organic run-rate; optimistic case assumes the "feature-rich AND efficient" positioning + AI whitespace claim actually lands as differentiated, per the SWOT's own "switching-primed user base" opportunity (Alcove/NotchNook/TopNotch churn) |
| Free-to-Pro conversion rate | 1.5% | 3% | 5% | Low end of general freemium range (§1.1), deliberately discounted from the 3–5% "typical" benchmark because Notch Pro's free tier is fully functional (weaker upgrade pressure than typical gated freemium); optimistic case reaches the low end of the cited "top performer" band, justified only if the one-free-trial-action mechanic (§3) performs as intended |
| One-time Pro price net of MoR fees | $22 × ~95.7% (Paddle 5%+$0.50) ≈ **$20.55 net** | same | same | §1.5 |
| Refund rate | 5% | 4% | 3% | §1.4, low end of general range given clear value prop + Seam-style generous refund norm already common in category |
| V2 hosted-AI subscription attach (month 13+, base/optimistic only) | Not modeled | 8% of Pro base converts to $5/mo hosted add-on | 15% of Pro base | Reasoned estimate — no v2 usage data exists yet; modeled only from month 13 onward per the locked v2 sequencing |
| Hosted-AI monthly churn (where modeled) | n/a | 6.5% | 5% | §1.5 B2C SaaS average / early-stage-good benchmark |
| Hosted-AI cost-to-serve | n/a | ~$1.50/active user/month (mid-point of §1.3's light/heavy estimate) | same | §1.3 |

### 12-month model (v1 only — one-time Pro purchase; v2 hosted tier not yet shipped)

| Scenario | Cumulative installs (12mo) | Cumulative Pro conversions | Gross Pro revenue | Refunds | Net Pro revenue (after MoR fee) |
|---|---|---|---|---|---|
| Conservative | ~9,600 | 144 (1.5%) | $3,168 | -$158 (5%) | **~$2,880** |
| Base | ~30,000 | 900 (3%) | $19,800 | -$792 (4%) | **~$18,240** |
| Optimistic | ~72,000 | 3,600 (5%) | $79,200 | -$2,376 (3%) | **~$74,610** |

**Honest read:** even the optimistic 12-month case is mid-five-figures, not anything close to justifying a $500K raise on its own in year one — consistent with the SWOT's own flag that the category ceiling is low ARPU for this investment size. Year one revenue from the consumer one-time-purchase tier is not the investment thesis; it's the foundation that (a) proves AI Quick Actions actually converts, generating the real usage data the v2 hosted tier needs to be priced correctly, and (b) builds the install base/brand that the V3 Team tier is explicitly gated on ("only viable once the consumer product has enough volume/brand to credibly sell into teams").

### 24-month model (v2 hosted-AI tier live from month 13, base/optimistic only — conservative case assumes v2 hosted tier is delayed/not yet shipped, consistent with "ship only once v1 data justifies it")

| Scenario | Months 13–24 new installs | Months 13–24 new Pro conversions | Hosted-AI subscribers (steady-state, month 24) | Monthly hosted-AI net revenue (month 24) | 24-month cumulative net revenue (Pro + hosted) |
|---|---|---|---|---|---|
| Conservative | ~9,600 (flat run-rate, no hosted tier) | 144 | 0 (not shipped) | $0 | **~$5,760** |
| Base | ~36,000 (modest growth) | 1,080 | ~158 (8% of ~1,980 cumulative Pro base) | ~$553 ($5/mo − ~$1.50 cost − churn-adjusted) | **~$44,000–48,000** |
| Optimistic | ~96,000 (compounding word-of-mouth + content lane) | 4,800 | ~1,260 (15% of ~8,400 cumulative Pro base) | ~$4,410 | **~$165,000–185,000** |

**Why the range is this wide, stated plainly:** the single biggest swing factor is not pricing or conversion-rate precision — it's whether organic installs compound (content/SEO/community building on itself, per the Plausible 17x case study in §1.2) or stay flat at launch-spike levels (the Product Hunt-only failure mode, per the 89%-wouldn't-relaunch finding). That is a growth-execution question, not a pricing-model question, which is exactly why Section 5 below treats CAC/channel strategy as load-bearing rather than a footnote.

---

## 5. CAC: What It Actually Means Here, and Whether Paid Acquisition Makes Sense

**Paid acquisition does not make sense for Notch Pro, and the evidence is specific, not just directional.** Section 1.2's most concrete data point is the $5,000-spent/zero-paying-customers Product Hunt ad case — a direct, documented failure in a closely analogous indie-software context. The structural reason it fails generalizes beyond that one case: **the category's revenue ceiling (Section 4's own numbers: a few thousand dollars a month in steady-state for a single Pro tier) cannot support a real paid-acquisition CAC.** A typical paid-channel CAC for consumer software runs $10–50+ per install even before accounting for the free-to-paid conversion discount — at a 3% base-case conversion rate, paying $20 CAC per *install* implies ~$667 CAC per *paying customer*, against a $20.55 net one-time purchase. That math doesn't close at any plausible paid CAC; it only closes on organic channels where the dominant cost is time, not media spend.

**So what is CAC here, concretely:**

- **Not a dollar figure to optimize against a target ROAS** — there is no media-spend line item to compute ROAS from, because the channels already locked in (Product Hunt, MacRumors threads, Reddit/YouTube content) are unpaid placements/community participation.
- **The real cost is founder/team time**: writing comparison content (the getseam.app/MacStories-style posts the competitor research shows dominate this category's discovery), maintaining presence in MacRumors threads and Reddit communities, producing the YouTube demo content that makes AI Quick Actions' "watch this" moment (the one virality candidate the product strategy doc itself flags as real-but-modest) actually travel. If priced as opportunity cost at, say, a blended $75/hr team rate and ~10 hours/week sustained on content/community (a reasoned estimate, not a benchmark — no source prices this specifically for this category), that's **~$3,000/month in CAC-equivalent spend**, which at the base-case 900 Pro conversions/year is **~$40/converted customer** — actually comparable to a *bad* paid CAC, except it's time already budgeted as part of running the business, and unlike paid spend it compounds (a MacRumors thread or YouTube video keeps converting for years; an ad stops the day spend stops, the same point the Plausible 17x case study makes about IndieHackers vs. PH).
- **One narrow exception worth flagging, not recommending for v1**: Setapp placement (used by 2–3 competitors per the competitor research) is technically a paid-acquisition-adjacent channel in the sense that Setapp's 70/30 (or 90/10 with referral) revenue share functions like a CAC paid in revenue-share rather than upfront spend — but this is a **distribution decision, not a paid-ads decision**, already flagged as a separate question for the upcoming distribution-strategy doc, and shouldn't be conflated with this section's "should we buy ads" answer, which is no.

**Bottom line for this document: CAC should be tracked as time-investment-per-channel (hours spent on PH prep, content posts published, MacRumors thread engagement, YouTube videos shipped) against installs/conversions attributable to each, not as a media-spend ROAS calculation** — and paid acquisition (search ads, social ads, PH sponsored placement) should be explicitly avoided for the v1/v2 horizon modeled here, revisited only if/when the V3 Team tier exists and a B2B-style paid-acquisition motion (LinkedIn ads, outbound) becomes viable against a materially higher per-seat ARPU than anything in the consumer tiers above.

---

## Summary: Decisions Made in This Document

| Decision | What | Why (traces to locked constraint) |
|---|---|---|
| Model | Hybrid: free core + paid AI (one-time BYO-key v1, metered-hosted subscription v2) | AI Quick Actions is the only feature with ongoing cost-to-serve and the only gated feature — cost structure, not just preference, demands different pricing shapes for v1 vs. v2 |
| Free tier | Entire non-AI MVP feature set, unlimited, no trial clock | Matches "retention/parity infrastructure, not revenue features" designation already locked |
| Pro price | $22 one-time, 3 devices | Inside category ceiling deliberately (not above) because v1's AI feature is BYO-key, not cost-absorbing — premium-without-premium-value mismatch avoided |
| Team tier | Directional only, no v1 price/scope | Explicitly stated as premature pre-volume per the locked V3 vision; included here only as a placeholder shape |
| Upgrade trigger | In-card paywall nudge at the moment of `.aiActionRequested` gate failure, with one free trial action | Highest-intent moment in the product; reuses the exact gate already built in `AIActionEngine` |
| CAC strategy | Time-investment in organic/content channels; no paid acquisition | Direct evidence (documented $5K/0-customer PH ad failure) plus category ARPU ceiling makes paid acquisition unprofitable at any modeled scale |
| Revenue expectation | Low five figures (conservative) to ~$75K (optimistic) net in year one; v2 hosted tier adds meaningfully only from month 13+ | Stated ranges with explicit assumptions, not false-precision single numbers, per total absence of public per-app revenue data in this category |

## Sources

- `docs/architecture/system-architecture.md` (§9 Licensing System)
- `docs/strategy/product-strategy.md` (§4 Revenue Mechanics)
- `docs/research/competitor-analysis.md` (pricing table, SWOT)
- `docs/research/user-personas.md` (AI power users persona)
- Conversion benchmarks: crazyegg.com, withdaydream.com, firstpagesage.com, medium.com/@adachenrekhi
- CAC/channel evidence: awesome-directories.com, indiehackers.com (×2), swiftjectivec.com
- AI pricing: cloudzero.com, anthropic.com, openai.com
- Refunds: adapty.io, gamedevreports.substack.com
- MoR fees: fungies.io, swell.is
