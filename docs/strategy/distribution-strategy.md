# Notch Pro — Distribution Strategy Decision: Direct vs. Setapp

*Builds on locked decisions: MAS technically ruled out (Carbon hotkeys + `.screenSaver` window level + Accessibility/sandbox incompatibility), Developer ID signed + notarized direct download via Paddle, Pro tier $22 one-time BYO-key, organic-only CAC. This doc resolves the Setapp distribution question raised but not settled in `docs/strategy/monetization-strategy.md`.*

---

## 1. Setapp's Real Economics

**1a. Revenue-share mechanism — confirmed, with one correction to the initial framing.**

It is not simply "engagement minutes." Setapp's actual formula, from its own developer documentation:

> `[developer revenue] = 70% total developer pool × ([your app's price-tier multiplier] / [sum of price-tier multipliers of all apps used by that subscriber that period])`

Key mechanics:
- **70%** of each subscriber's fee is split among the apps *that subscriber used* in the billing period, weighted by each app's assigned **price tier** — usage is binary-gated ("did you use it this period," yes/no) rather than metered by frequency or duration: *"the terms of revenue distribution being equal for apps used only once and for apps used every day."*
- An additional **20% Partner fee** goes to whichever developer's referral link brought that specific subscriber in — a developer who actively drives signups to Setapp can earn up to **90%** of that subscriber's revenue share for that subscriber specifically.
- Payouts process monthly, on the 1st, for the prior month's accrued balance.
- *(Confidence: High — sourced directly from Setapp's developer docs.)*

**1b. Real payout figures — not confirmable at the individual-developer dollar level.**

No credible source with concrete monthly dollar figures for a comparable indie Mac utility developer was found. Setapp's own illustrative math shows **sub-linear** returns to price — *"raising the price from $10 to $20 may increase revenue from $2.33 to $3.50"* per engaged user per month (roughly 50% more revenue for 100% more nominal price, because the multiplier-weighted pool dilutes as more apps are used by the same subscriber). Developer forum/blog commentary characterizes the model as low-and-unpredictable for non-flagship apps. *(Confidence: Low on absolute $ figures — explicit gap, not papered over.)*

**1c. Setapp subscriber base — confirmed at order-of-magnitude.**

~2 million total accounts (free trial + paid combined) by 2025; 260+ apps in the catalog; subscribers use 5–7 apps/month on average, 20–30 min/day total session time across the whole bundle — per-app engagement is necessarily thin when spread across that many concurrent apps. *(Confidence: Medium — aggregator/historical sources, not Setapp's own current investor-grade disclosure.)*

**Buyer psychology — the decisive point, confirmed by mechanism, not just inference:** Setapp subscribers have already paid $9.99/mo *before* discovering any specific app. Their marginal decision is "is this worth opening," not "is this worth $22." Categorically different psychology from a direct-download visitor making one discrete $22 purchase decision.

**1d. Setapp restrictions relevant to Notch Pro — confirmed, and this is the load-bearing finding of this entire document.**

From Setapp's own developer requirements ("Not allowed functionality"):
- Paid features or app components
- Proprietary installer and update frameworks
- **Activation and licensing mechanisms**
- Built-in stores and in-app purchases

And from Setapp's "Limitations in Setapp apps" support article: features requiring users to pay on top of their subscription (including in-app purchases) are prohibited. Developers must **disable and unlink** licensing/activation frameworks for the Setapp build.

This conflicts directly, at the architecture level, with two things already built:
- **`system-architecture.md` §9's entire `Licensing` module** (`LicenseManager`, device-binding, tier-based entitlement, 14-day offline grace) — Setapp's rules require this be stripped/disabled in a Setapp build. Not reconfigured — disabled.
- **The $22 one-time Pro tier itself** — Setapp requires AI Quick Actions be unlocked free for every active subscriber, gated only by their Setapp subscription, not Notch Pro's licensing.

**The one real exception, and it favors Notch Pro's specific architecture:** Setapp explicitly carves out third-party API cost-passthrough — *"some exceptions may occur due to the variety of business models that our partners use,"* naming OpenAI/cloud-storage costs directly, and explicitly endorsing BYO-key: *"You can use your own OpenAI key within Setapp for AI+ apps... you don't need to upgrade your plan to AI+"* (citing TypingMind, Elephas as precedent). Notch Pro's BYO-key v1 architecture is unusually Setapp-compatible relative to a hosted-cost model — the one feature that would otherwise be impossible to give away free (metered AI inference) is exactly the one Notch Pro doesn't have to absorb, since the user supplies their own key regardless of channel.

**Real-world corroboration:** NotchNook (already Setapp-listed per the competitor research) shows this pattern in the wild — Setapp reviewers note the standalone $25 direct version has features the Setapp version lacks. This is the visible symptom of "no separate licensing tiers": NotchNook ships a feature-reduced build to Setapp rather than its full gated-tier direct build.

---

## 2. Direct-Download Conversion/Trust Friction

**Gatekeeper mechanics, notarized vs. not — confirmed.** A notarized, Developer-ID-signed app (Notch Pro's actual model) shows a materially less alarming dialog than an unsigned one — Apple's framing for a notarized app is "checked for malicious software, none detected," not a malware warning. As of macOS Sequoia, users go through System Settings → Privacy & Security → "Open Anyway" → password confirm — more steps than the old Control-click bypass, but not a "this might be malware" warning for a properly notarized app.

**Bounce-rate at this step — indicative, not precise.** Direct-download landing pages convert roughly 5–12% of visitors to installs vs. 20%+ for App Store listings (single aggregator source, Medium confidence). A separate data point: ~70% of general macOS users prefer trusted-platform downloads, while 30–40% of "professional users" prefer direct downloads for specialized tools — this segments cleanly with Notch Pro's actual target persona (developers/power users), suggesting the relevant conversion population skews toward the more direct-download-tolerant segment, not the general macOS population. A third point: ~89% of apps distributed outside the Mac App Store run unsandboxed — Notch Pro's non-sandboxed posture is the category norm for direct-distributed utilities, not an outlier.

**Qualitative confirmation from indie developers in this exact situation:** trust friction is real and named explicitly (2026-era caution toward small software projects, amplified by AI-slop dilution of trust generally) — but the consistent theme across multiple indie-developer interviews is that **discovery/marketing, not Gatekeeper friction itself, is the dominant bottleneck.** This corroborates the already-locked decision to invest in organic content over paid acquisition: the friction that matters most is pre-click awareness, not post-click dialogs.

---

## 3. Mac App Store Rejection Precedent — Concrete, Not Just Inferred

Two independent, concrete lines of evidence beyond sandbox-policy inference:

**3a. Category-wide precedent (window management — directly analogous to Notch Pro's Accessibility-adjacent, always-on-top mechanics):** Magnet (the original paid MAS window manager) and Rectangle (its free successor) are the standard citation here. Documented account: *"After 2016, Apple disallowed similar apps to be published on the Mac App Store because Apple enabled the sandbox setting for all new apps, and with this setting, there is no permission for the app to move or resize windows."* Rectangle has never been MAS-distributed; Magnet's listing predates the sandbox mandate and is grandfathered, not newly approvable under current rules. This is the cleanest available "an entire feature category was retroactively excluded from MAS by sandbox policy" precedent, and it's structurally the same mechanism excluding Notch Pro.

**3b. Mechanism-specific rejection report (global hotkeys / `CGEventTap`):** A repeatedly-referenced developer account describes an MAS submission rejected specifically for calling `CGEvent.tapCreate` to implement global hotkeys — Apple's objection was that this globally monitors all keyboard input. Apps using `MASShortcut` (a framework avoiding `CGEventTap`'s system-wide keystroke-monitoring posture) reportedly don't trigger the same rejection — confirming the trigger is the specific API surface, not "hotkeys" in the abstract. Notch Pro's `HotkeyManager` already uses Carbon `RegisterEventHotKey` (the safer, non-`CGEventTap` path) — but the harder, unavoidable blocker remains **Accessibility API access**, which no sandboxed app can obtain regardless of which hotkey API is used.

**Conclusion:** the MAS exclusion is fully supportable with real citations, not just sandbox-documentation inference.

---

## 4. Launch Sequencing Recommendation

**Direct-download first. Evaluate Setapp only after v1 ships and Pro-tier conversion data exists — earliest realistic Setapp entry is 6+ months post-launch, and only as a free-tier-equivalent listing, never as the vehicle for the $22 Pro tier.**

**Why the licensing-system conflict isn't a minor config difference — it's a second product/build variant.** Setapp's "no licensing, everything unlocked" rule means a Setapp build cannot ship the same binary with the same gating as the direct build. It requires either a Setapp-specific build with `LicenseManager`/`AIActionEngine` gating compiled out (AI unlocked unconditionally, relying entirely on BYO-key for cost control — Setapp's sanctioned pattern), or accepting ongoing dual-build-config maintenance cost. Shipping a second build variant that disables the just-engineered, NotchNook-failure-avoiding licensing system *before* the primary direct-sale channel has validated demand is the wrong sequencing — it pays integration cost for a channel before knowing if the core product/pricing works at all.

**The "incremental reach vs. cannibalization" tension is real but not actually symmetric.** Setapp's incremental reach is engagement-pool revenue with high variance and no confirmable typical payout (§1b — genuinely unknown). Cannibalization is concrete: any direct-purchase customer who would have paid $22 once can instead get full AI Quick Actions free through an existing $9.99/mo Setapp subscription they may already hold for unrelated apps. Because Setapp requires full unlock for subscribers, this is "100% of the gated feature, for that subscriber population, with zero marginal revenue beyond the pool slice" — not "some cannibalization." Launching both simultaneously means giving away the only revenue-bearing feature in exchange for an unproven, historically modest payout, while the direct channel hasn't yet established its own baseline. Not a coin-flip — a clear case for sequencing.

**The BYO-key UX friction does fight Setapp's "feels free" psychology, but less than it first appears.** A Setapp subscriber's mental model is "I already pay for unlimited access" — asking them to set up a separate Claude/OpenAI account is a bigger ask of that psychology than of a direct buyer who just made one deliberate purchase decision. Real but not fatal: Setapp explicitly designed around exactly this pattern for other AI apps (TypingMind, Elephas precedent). If pursued later, BYO-key isn't a blocker — but it will convert worse on Setapp than direct, reinforcing that Setapp is a reach/awareness play, not a revenue-equivalent channel.

**Decisive sequencing:**
1. **Launch direct-only.** Validate $22 Pro conversion rate, organic-CAC payback, and licensing-system behavior in the field (14-day grace period, 3-device binding, tier-based entitlement) with real users before adding channel complexity.
2. **Re-evaluate Setapp at the 6-month mark.** If direct conversion is healthy and the team wants pure incremental top-of-funnel reach (not revenue), list a Setapp-specific build with AI Quick Actions unlocked unconditionally, explicitly accounting for the second-build-variant engineering cost and the fact that this listing will not move the $22 Pro-tier revenue needle — its value is exposure to Setapp's ~2M-account base and the review-volume/word-of-mouth that comes with being a Setapp-featured app (NotchNook's 1.4k Setapp reviews, cited in the competitor doc, is real distribution value independent of dollar payout).
3. **Never use Setapp as the Pro-tier monetization channel.** It structurally cannot be — Setapp's rules forbid the licensing mechanism the Pro tier depends on. Any Setapp listing is, by design, a free-tier-equivalent-plus-AI distribution play, not a second storefront for the $22 product.

---

## 5. Revenue/Reach Comparison

| Dimension | Direct-Only | Direct + Setapp |
|---|---|---|
| **Who pays whom, when** | User pays Paddle once ($22); Paddle remits ~95.7% net (~$20.55) per the monetization doc. Single, traceable transaction per customer. | Subscriber pays Setapp $9.99/mo for *all* their apps; Setapp pays Notch Pro monthly from the 70% pool, weighted by price-tier-multiplier ÷ sum of multipliers of apps that subscriber used that month. No per-customer transaction — pooled, variance-heavy, confirmed-mechanism but unconfirmed-magnitude. |
| **Reach/audience** | Limited to organic-content-driven discovery + willingness to make a discrete $22 decision and tolerate Gatekeeper friction. Skews toward the direct-download-tolerant professional segment — matches Notch Pro's actual persona. | Adds exposure to ~2M Setapp accounts, but per-app engagement is thin (5–7 apps/month shared). Genuinely incremental population (many would never pay $22 directly), but converts to dollars unpredictably. |
| **AI Quick Actions / BYO-key** | No restriction — full tier-based gating, enforced inside `AIActionEngine` exactly as architected. | Must be unlocked unconditionally for all subscribers (Setapp forbids paid features/licensing). BYO-key is Setapp-sanctioned as the cost-control mechanism — feature can exist, never as a paywalled tier. |
| **Licensing system (§9)** | Fully applicable, unmodified. | Cannot ship as-is — requires disabling/unlinking the entire `LicenseManager` subsystem for that build. Second build target/configuration required. |
| **Engineering/ops cost** | Zero incremental. | Second build variant, second QA surface, ongoing config-divergence maintenance, Setapp submission/review relationship. |
| **Revenue predictability** | High — known price, known MoR fee, direct per-sale attribution. | Low — pooled, usage-gated (binary per period), price-tier-weighted, diluted by however many other apps the subscriber uses that month. No comparable-app dollar figures found to anchor expectations. |
| **Fit with locked decisions** | Fully consistent with the locked Paddle/Developer-ID/organic-CAC strategy. | Sits in tension with the just-engineered, NotchNook-failure-avoiding tiered-entitlement licensing system — not a contradiction, but Setapp's version of Notch Pro is, by definition, the free tier plus AI, not "Notch Pro" as priced/licensed everywhere else. |

**Bottom line:** direct-only is the correct launch configuration. Setapp remains a legitimate, well-precedented secondary reach channel for later (NotchNook, MacNotch, Brow all do this) — but only as a free-tier-equivalent listing added after direct-channel economics are validated, never as a vehicle for the $22 Pro-tier sale.

## Sources

- `docs.setapp.com/docs/distributing-revenue`, `docs.setapp.com/docs/setapp-membership-revenue`, `docs.setapp.com/docs/preparing-your-application-for-setapp`, `support.setapp.com` (limitations article)
- Setapp subscriber-base aggregators: TechCrunch historical reporting, TechLila, Wikipedia
- ScreenFast 2026 conversion-benchmark aggregation (direct vs. MAS landing page conversion)
- TheSweetBits 2026 indie-developer interview (trust friction, discovery bottleneck)
- Stack Overflow / developer forum: Magnet/Rectangle post-2016 MAS sandbox exclusion; `CGEventTap` rejection report
- `docs/architecture/system-architecture.md` (§9 Licensing System)
- `docs/strategy/monetization-strategy.md`, `docs/research/competitor-analysis.md` (NotchNook/MacNotch/Brow Setapp precedent)
