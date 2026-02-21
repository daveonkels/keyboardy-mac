# Product Plan: Keyboardy

**Date:** 2026-02-20
**Platform:** macOS
**Status:** Phase 1 — Discovery & Validation

---

## Problem Statement

Mac users know keyboard shortcuts are faster than clicking, yet consistently fall back to the mouse because shortcuts haven't been committed to muscle memory. Existing tools either show static shortcut lists (which users ignore) or rely on stale curated databases that can't keep up with app updates. No tool currently learns from a user's *individual behavior* to surface only the shortcuts that matter to them.

## Target Users

- **Mac power users** — developers, designers, knowledge workers who spend 6-10+ hours/day in desktop apps
- **Developers on macOS** — ~12-15M professional developers use macOS (33.2% of 36.5M global devs, Stack Overflow 2025)
- **Keyboard-curious users** — people who know they *should* use shortcuts but lack the habit
- **Enterprise IT/training** — companies standardizing productivity practices across teams

## Pain Points

1. **Shortcut amnesia** — users learn a shortcut, forget it within days because there's no reinforcement loop tied to their actual workflow
2. **Irrelevant training** — existing tools present shortcuts curated by someone else's idea of "important"; users get bombarded with shortcuts they'll never use
3. **Stale databases** — apps like Mouseless (discontinued) and ShortcutFoo (web-only) maintain static shortcut lists that go stale as apps update
4. **Context switching** — web-based trainers (ShortcutFoo) and flashcard apps require you to leave your workflow to practice; the training is disconnected from real usage
5. **No feedback loop** — users have no visibility into their keyboard vs. mouse habits; they can't measure improvement
6. **Reference-only tools feel like work** — CheatSheet (discontinued), KeyCue ($39.99), and KeyClu (free) show shortcut lists but don't actively train or adapt to the user

## Severity Score: 7/10

**Strong problem with clear market gap.** The problem is experienced multiple times daily by the target audience. While workarounds exist (memorization, cheat sheets), none combine dynamic discovery + behavioral learning + active training. The closest historical product (Hotkey EVE) has been dead since 2013, and Mouseless (the best training UX) was archived in 2022. The market is ripe for a modern, well-executed solution.

## Frequency

Multiple times per hour for active users. Every mouse click on a menu item or toolbar button that has a keyboard equivalent is a missed opportunity. A typical developer might perform 50-200+ such actions per day across their IDE, browser, terminal, and communication tools.

## Current Solutions & Their Limitations

| Solution | Approach | Limitation |
|----------|----------|------------|
| **KeyCue 11** ($39.99+) | Dynamic shortcut reference via menu bar scanning | Reference-only — no training, no behavior tracking |
| **KeyClu** (free, open source) | CheatSheet replacement, dynamic menu bar scanning | Reference-only — no training, no analytics |
| **Mouseless** ($20, discontinued 2022) | Static DB of 1000+ shortcuts, interactive drills | Dead project, stale shortcuts, Electron bloat, no dynamic discovery |
| **ShortcutFoo** ($8/mo web) | Spaced repetition training for curated shortcut sets | Web-only, static DB, disconnected from actual workflow |
| **Hotkey EVE** (free, abandoned 2013) | Passive nudges when mouse used instead of shortcut | Dead since 2013, Intel-only, no modern macOS support |
| **Homerow** ($49.99) | Vim-style labels on all UI elements | Different problem — keyboard navigation, not shortcut training |
| **Shortcut Keeper** ($3.99) | Manual shortcut collection | User must curate everything manually |

## Opportunity Assessment: STRONG

**Nobody is doing all three: dynamic discovery + behavioral learning + active training.**

- KeyCue/KeyClu do dynamic discovery but not training
- Mouseless/ShortcutFoo do training but with static databases
- Hotkey EVE did behavioral nudging but is 13 years dead
- No existing product combines these three capabilities

The two apps that came closest to our concept (Hotkey EVE and Mouseless) are both dead. This is not because the market doesn't exist — it's because neither was sustained as a business. Keyboardy can succeed where they didn't by:
1. Using a sustainable pricing model (not free like EVE, not one-time like Mouseless)
2. Building on modern macOS APIs (Swift, Accessibility API, SwiftData)
3. Adding the social/competitive layer (web leaderboard) for retention and viral growth

## Recommendation: BUILD

### Why Build

1. **Clear product gap** — no active product combines dynamic shortcut discovery with behavioral learning
2. **Growing target market** — 100M+ Mac users, 12-15M developers on macOS, remote work driving productivity tool adoption
3. **Proven demand signals** — Raycast ($47.8M raised), keyboard-first computing movement (Vim/Neovim at 38.3% developer adoption), ergonomic input market growing at 8% CAGR
4. **Technical moat** — behavioral learning model creates personalized data that gets more valuable over time; hard for reference-only tools to replicate
5. **Viral mechanics** — web leaderboard doubles as marketing; keyboard efficiency scores are shareable
6. **Low technical risk** — macOS Accessibility API for shortcut discovery is well-established (KeyCue, KeyClu prove the approach)

### Key Risks

1. **Accessibility permissions friction** — requires System Settings grant; onboarding must handle this gracefully
2. **Toolbar/non-menu actions** — menu bar shortcuts are easy to sniff; toolbar buttons and custom controls require hybrid approach (dynamic + curated fallback)
3. **Privacy perception** — tracking all mouse/keyboard actions could feel invasive; must be transparent about what's logged and keep all data local
4. **Apple competition** — Apple could theoretically add shortcut training to macOS, though this is unlikely given their track record

### MVP Scope

**Core features for v1.0:**
1. **Shortcut Sniffer** — Accessibility API-powered dynamic shortcut discovery from any app's menu bar
2. **Behavior Tracker** — background monitoring of mouse clicks on menu items with keyboard equivalents, building per-app action ledger
3. **Smart HUD** — glassmorphic notification when mouse rate for an action exceeds user threshold, showing the shortcut they should have used
4. **Threshold Logic** — only trigger HUD when: `mouse_rate > X%` AND `action_count > minimum` AND `cooldown_elapsed`
5. **Menu Bar Status** — icon with quick stats (today's efficiency score, improvement trend)
6. **Settings** — HUD size, position, frequency, per-app thresholds, enable/disable per app

**Deferred to v1.1+:**
- Keyboard efficiency scorecard with detailed analytics
- Web leaderboard with anonymized profiles
- Spaced repetition for "new" shortcut suggestions
- Focused learning sessions ("learn Figma shortcuts in 10 min")
- Toolbar button → menu action mapping
- Export/share efficiency reports
- Setapp distribution

## Positioning

**Tagline:** "Your keyboard coach — learns your habits, teaches what matters"

**Value Proposition:** Keyboardy watches how you work and only teaches you the keyboard shortcuts you actually need. No generic lists, no stale databases — just personalized, data-driven nudges that make you measurably faster.

**Differentiator vs. KeyCue:** "KeyCue shows you all shortcuts. Keyboardy teaches you the ones you need."

**Differentiator vs. Mouseless:** "Mouseless had a curated database of 1000 shortcuts from 2022. Keyboardy reads shortcuts directly from your apps, in real time, and only shows you the ones you keep reaching for the mouse to do."

## Pricing Strategy

**Freemium with premium tier:**
- **Free tier:** HUD notifications for up to 3 apps, basic menu bar stats
- **Pro ($4.99/mo or $29.99/yr):** Unlimited apps, detailed analytics/scorecard, leaderboard participation, export data, priority support
- **Lifetime option ($49.99):** For users who hate subscriptions — common in Mac indie market

**Rationale:** Positioned between KeyClu (free reference) and KeyCue ($39.99 perpetual / $19.99/yr). The behavioral data and training features justify the premium over free reference tools. Lifetime option captures the Mac power user who values one-time purchases.

## App Store Optimization (ASO) — Initial Keywords

**Primary:** keyboard shortcuts, shortcut trainer, keyboard coach, productivity
**Secondary:** keyboard efficiency, mouse free, shortcut helper, learn shortcuts, mac productivity
**Long-tail:** keyboard shortcut trainer mac, learn keyboard shortcuts macOS, keyboard vs mouse

## Technical Foundation

- **Language:** Swift 6+ / SwiftUI
- **Data:** SwiftData (local-first, no cloud dependency for core features)
- **Shortcut Discovery:** macOS Accessibility API (`AXUIElement`, `AXMenuItemCmdChar`, `AXMenuItemCmdModifiers`)
- **Event Monitoring:** `CGEvent` tap for mouse click interception + Accessibility API for identifying clicked elements
- **HUD:** `NSPanel` with `NSVisualEffectView` for glassmorphic appearance
- **Distribution:** Mac App Store + direct download (for Accessibility entitlements) + Setapp (future)
- **Minimum macOS:** 14.0 Sonoma (for latest SwiftData and Accessibility improvements)

---

## Decision Gate

**Recommendation: PROCEED TO PHASE 2 (Market Research + Competitive Analysis)**

The idea validates strongly:
- Clear problem with daily frequency
- No active competitor doing dynamic discovery + behavioral learning + training
- Growing target market (100M Mac users, keyboard-first movement)
- Sustainable business model at $29.99/yr
- Low technical risk with proven macOS APIs

Next steps: Deep competitive analysis and market sizing to refine positioning and pricing.
