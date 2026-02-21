# Competitive Analysis: Keyboardy

**Date:** 2026-02-20
**Market:** macOS Keyboard Shortcut Tools

---

## Competitor Landscape

### Direct Competitors (Shortcut Reference/Training)

#### 1. KeyCue 11 (Ergonis Software) — Market Leader

- **Status:** Active, v11.1.1 (March 2025)
- **Category:** Market leader in shortcut reference
- **Pricing:**
  - Basic: $39.99 perpetual license
  - Advanced: $19.99/year (updates + support)
  - Business: $39.99/year per user
- **Platform:** Direct download, Setapp
- **Discovery Method:** Dynamic — reads menu bar via Accessibility API + system hotkeys
- **Key Features:** Hold Cmd to see all shortcuts, keyword search, custom shortcuts, Light/Dark themes, Unicode 15, macOS Sequoia support
- **Training Features:** None — reference only
- **Strengths:** 20+ years of development, reliable, comprehensive menu bar scanning, Setapp distribution, actively maintained
- **Weaknesses:** No behavioral learning, no training mode, no analytics, premium pricing for a reference tool, not on Mac App Store

#### 2. KeyClu (Sergii Tatarenkov) — Free Alternative

- **Status:** Active, v0.31 (January 2026)
- **Category:** Free CheatSheet replacement
- **Pricing:** Free (donations via Ko-fi/PayPal)
- **Platform:** GitHub, Homebrew, direct download
- **Discovery Method:** Dynamic — reads menu bar, same approach as CheatSheet
- **Key Features:** Double-tap Cmd to view shortcuts, bookmarks, collapsible groups, export to Markdown, skhd integration
- **Training Features:** None — reference only
- **License:** BSD-3-Clause-Clear (open source)
- **Strengths:** Free, actively maintained, open source, recommended by CheatSheet developer, modern codebase
- **Weaknesses:** No training, no analytics, limited discoverability (no App Store presence), volunteer-maintained

#### 3. Mouseless (Ueberdosis/Tiptap) — DISCONTINUED

- **Status:** Archived October 2022
- **Category:** Best training UX in the category (was)
- **Pricing:** $20 one-time (was also on Setapp)
- **Platform:** Direct download (Electron/Vue.js)
- **Discovery Method:** Static — curated database of 1000+ shortcuts for 30+ apps
- **Key Features:** Interactive 5-minute training sessions (~10 shortcuts each), per-app drills, automatic keyboard layout translation, menu bar mode
- **Training Features:** Yes — interactive drills, bite-sized sessions, muscle memory focus
- **Strengths:** Best training UX concept in the space, good app selection
- **Weaknesses:** Dead project, stale shortcut database, Electron (resource-heavy), static database goes out of date, no dynamic discovery

#### 4. ShortcutFoo — Web-Based Trainer

- **Status:** Active
- **Category:** Web-based shortcut training platform
- **Pricing:** $8/month (Personal plan)
- **Platform:** Web browser only
- **Discovery Method:** Static — curated sets for 30+ apps
- **Key Features:** Spaced repetition, Learn-Practice-Test model, 6-level progression system, timed tests, Mac + Windows support
- **Training Features:** Yes — active recall, spaced repetition, gamification
- **Strengths:** Well-designed learning methodology, broad app coverage, active development
- **Weaknesses:** Web-only (not integrated into macOS workflow), subscription pricing, static database, no behavioral learning, requires context switching to train

#### 5. Hotkey EVE — ABANDONED

- **Status:** Abandoned since August 2013
- **Category:** Passive shortcut trainer (closest to Keyboardy concept)
- **Pricing:** Free
- **Discovery Method:** Dynamic — monitored mouse actions on menu items and showed keyboard alternative
- **Training Features:** Yes — passive nudges when mouse used for a shortcuttable action
- **Strengths:** *Exactly* the behavioral training concept we're building. Proved the concept works.
- **Weaknesses:** Dead for 13 years, Intel-only, incompatible with modern macOS, limited app support (Safari, Mail, Chrome, Finder only)

### Indirect Competitors (Keyboard Navigation / Efficiency)

#### 6. Homerow

- **Status:** Active
- **Pricing:** $49.99 one-time (all personal Macs)
- **Approach:** Vim-style keyboard labels on ALL clickable UI elements
- **Relevance:** Solves a different problem (keyboard navigation vs. shortcut training) but targets the same audience

#### 7. Raycast

- **Status:** Active, VC-funded ($47.8M total)
- **Pricing:** Free / $8/mo Pro
- **Approach:** App launcher + extensions + workflows
- **Relevance:** Adjacent product — keyboard-first workflow tool, validates the market

#### 8. Shortcut Keeper

- **Status:** Active, v2.3.3 (November 2025)
- **Pricing:** $3.99 one-time (Mac App Store)
- **Approach:** Manual shortcut collection — user curates their own reference
- **Relevance:** Low — requires manual effort, no dynamic discovery or training

---

## Feature Comparison Matrix

| Feature | Keyboardy (planned) | KeyCue 11 | KeyClu | Mouseless | ShortcutFoo | Hotkey EVE |
|---------|---------------------|-----------|--------|-----------|-------------|------------|
| Dynamic shortcut discovery | ✅ | ✅ | ✅ | ❌ (static DB) | ❌ (static DB) | ✅ (limited) |
| Behavioral learning | ✅ | ❌ | ❌ | ❌ | ❌ | ✅ (basic) |
| Smart HUD notifications | ✅ | ❌ | ❌ | ❌ | ❌ | ✅ |
| Per-app action tracking | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Mouse vs. keyboard analytics | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Threshold-based triggers | ✅ | ❌ | ❌ | ❌ | ❌ | ❌ |
| Interactive drills | 🔜 (v1.1) | ❌ | ❌ | ✅ | ✅ | ❌ |
| Spaced repetition | 🔜 (v1.1) | ❌ | ❌ | ❌ | ✅ | ❌ |
| Web leaderboard | 🔜 (v1.1) | ❌ | ❌ | ❌ | ❌ | ❌ |
| Shortcut list reference | 🔜 (v1.1) | ✅ | ✅ | ✅ | ✅ | ❌ |
| Custom shortcut creation | ❌ | ✅ | ❌ | ❌ | ❌ | ❌ |
| Menu bar status | ✅ | ❌ | ❌ | ✅ | ❌ | ❌ |
| Native macOS (Swift) | ✅ | ✅ | ✅ | ❌ (Electron) | ❌ (Web) | ✅ |
| macOS Sequoia+ support | ✅ | ✅ | ✅ | ❌ | N/A | ❌ |
| Active development | ✅ (new) | ✅ | ✅ | ❌ (archived) | ✅ | ❌ (2013) |

---

## Pricing Comparison

| Product | Model | Price | Annual Cost |
|---------|-------|-------|-------------|
| **KeyClu** | Free / open source | $0 | $0 |
| **Shortcut Keeper** | One-time | $3.99 | $3.99 |
| **ShortcutFoo** | Subscription | $8/mo | $96/year |
| **KeyCue Advanced** | Subscription | $19.99/yr | $19.99 |
| **Mouseless** (was) | One-time | $20 | $20 |
| **Keyboardy (planned)** | Freemium + sub | $4.99/mo or $29.99/yr | $29.99 |
| **KeyCue Basic** | Perpetual | $39.99 | $39.99 (one-time) |
| **Homerow** | One-time | $49.99 | $49.99 (one-time) |
| **Keyboardy Lifetime** | Perpetual | $49.99 | $49.99 (one-time) |

**Pricing Insight:** $29.99/yr positions Keyboardy between free tools (KeyClu) and premium reference tools (KeyCue). The behavioral training features justify the premium over KeyClu. The lifetime option at $49.99 captures one-time purchase preference common in the Mac indie market.

---

## SWOT Analysis: Keyboardy

### Strengths
- **Unique value prop** — only product combining dynamic discovery + behavioral learning + active training
- **Native Swift/SwiftUI** — lightweight, no Electron bloat, fully integrated with macOS
- **Personalized by design** — behavioral data makes the product more valuable over time for each user
- **Viral potential** — web leaderboard creates shareable content and organic marketing
- **Privacy-first** — all data stays local on the user's Mac

### Weaknesses
- **New entrant** — no brand recognition, no existing user base
- **Accessibility permissions** — onboarding friction; users must grant access in System Settings
- **Menu-bar-only limitation initially** — can't detect shortcuts for toolbar buttons or custom controls in v1.0
- **Solo developer risk** — sustainability depends on one person's bandwidth (if indie)

### Opportunities
- **Dead competitors** — Hotkey EVE (2013) and Mouseless (2022) left the market; their users are underserved
- **Growing keyboard-first movement** — Vim/Neovim at 38.3% developer adoption, Raycast at $47.8M funding
- **Remote work tailwind** — productivity tools market growing, remote workers investing more in efficiency
- **Setapp distribution** — 1M+ subscribers, curated discovery, 70% revenue share
- **Enterprise/team** — companies could deploy this for productivity training across teams

### Threats
- **KeyCue adds training** — Ergonis has the dynamic discovery; adding training features would close the gap
- **Apple builds it in** — macOS could add native shortcut training (unlikely but possible)
- **Privacy backlash** — if users perceive behavior tracking as invasive despite data being local
- **Market too niche** — keyboard shortcut training may be a "nice to have" that users don't pay for

---

## Feature Gaps (Opportunities)

1. **Behavioral learning from individual usage** — nobody does this
2. **Threshold-based smart notifications** — nobody does this
3. **Keyboard efficiency analytics/scorecard** — nobody does this
4. **Public web leaderboard** — nobody does this
5. **Combined dynamic discovery + active training** — nobody does this in a single product
6. **Modern native macOS shortcut trainer** — both trainers (Mouseless, Hotkey EVE) are dead or web-only

---

## Market Positioning Map

```
                    Training/Active Learning
                           ▲
                           │
        ShortcutFoo        │        Keyboardy ⭐
        (web, static)      │        (native, dynamic, behavioral)
                           │
                           │
  ──── Static Database ────┼──── Dynamic Discovery ────▶
                           │
        Mouseless (dead)   │        KeyCue / KeyClu
        (training + static)│        (reference + dynamic)
                           │
                           │
                    Reference/Passive
```

**Keyboardy occupies the top-right quadrant** — the only position that combines dynamic shortcut discovery with active training/learning. No existing product sits here.

---

## Strategic Positioning Recommendation

**Position as:** "The keyboard coach that learns your habits" — not a shortcut reference tool (KeyCue territory), not a flashcard app (ShortcutFoo territory), but a personalized behavioral trainer that integrates into your actual workflow.

**Primary differentiation:** Behavioral learning from individual usage patterns. This creates a personalized experience that no reference tool or static trainer can match.

**Secondary differentiation:** Dynamic shortcut discovery means shortcuts are always current — no stale databases.

**Don't compete on:** Shortcut list completeness (KeyCue wins), training drill variety (ShortcutFoo wins), price (KeyClu is free). Compete on the *integration of all three capabilities* plus behavioral personalization.
