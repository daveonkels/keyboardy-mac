<div align="center">

```
╭───╮ ╭───╮ ╭───╮ ╭───╮ ╭───╮ ╭───╮ ╭───╮ ╭───╮ ╭───╮
│ K │ │ E │ │ Y │ │ B │ │ O │ │ A │ │ R │ │ D │ │ Y │
╰───╯ ╰───╯ ╰───╯ ╰───╯ ╰───╯ ╰───╯ ╰───╯ ╰───╯ ╰───╯
```

**Catch yourself reaching for the mouse.**

A macOS app that watches you click menu items — and quietly teaches you the keyboard shortcut you keep clicking past.

`status: early — pre-alpha · platform: macOS 15+`

</div>

---

## The idea

Most macOS power-user shortcuts are sitting right next to the menu items you click every day. You see `⌘⇧F` in the dropdown a hundred times and never internalize it, because the mouse already finished the job.

Keyboardy notices when that's happening and nudges you — once, briefly, and only when you've earned the nudge by clicking the same item enough times that learning the shortcut would actually pay off.

## How it works

1. A global `CGEvent` tap watches mouse clicks system-wide.
2. When you click, the Accessibility API (`AXUIElement`) identifies what was clicked. If it's a menu item with a keyboard shortcut attached, that's a learnable moment.
3. The behavior tracker keeps a per-action ledger: how many times you mouse-clicked it vs. used the shortcut, with a cooldown.
4. When mouse-rate > 70%, count > 5, and 30 minutes have passed since the last nudge, a glassmorphic HUD slides in showing the action name and shortcut. It auto-dismisses; it doesn't appear while you're typing or in fullscreen.

A companion browser extension (Chrome + Firefox) extends the same detection to web app menus where the Accessibility API alone falls short.

All data is local — SwiftData on disk, no telemetry, no account.

## Features

- **Passive learning loop** — no shortcut quizzes, no flashcards, no "tip of the day". The app watches what you actually do, and only intervenes when there's a clear payoff.
- **Glassmorphic HUD** — top-right `NSPanel` with `NSVisualEffectView` and entry/exit animations. Suppressed during typing and fullscreen.
- **Menu bar dropdown** — today's "efficiency %" (shortcuts vs. mouse-clicks for actions you know), top 3 shortcuts to learn next.
- **Per-app tracking** — enable or disable on a per-app basis.
- **Browser extension** — Chrome and Firefox companions detect clicks inside web apps where the macOS AX tree is opaque.
- **Native, lightweight** — Swift 6, strict concurrency, zero third-party deps in the core app. Target: <2% CPU, <50 MB memory.

## Architecture

```
Keyboardy/
├── App/                # @main, AppDelegate, AppCoordinator
├── Services/
│   ├── AccessibilityService    — AX menu scan, click target ID
│   ├── EventMonitorService     — CGEvent tap
│   ├── BehaviorTracker         — action ledger, mouse rates
│   ├── ThresholdEngine         — when to show HUD
│   └── HUDPresenter            — NSPanel lifecycle
├── Features/
│   ├── MenuBar/        # NSStatusItem + dropdown
│   ├── HUD/            # NSPanel + SwiftUI content
│   ├── Settings/       # SwiftUI Settings scene
│   └── Onboarding/     # First-launch flow
└── Models/             # SwiftData: TrackedApp, ShortcutAction, ActionEvent
```

- SwiftUI for Settings and Onboarding; AppKit (`NSPanel`, `NSStatusItem`) where AppKit is still the right tool.
- Protocol-based services so the threshold and behavior layers can be unit-tested without the AX runtime.

## Requirements

- macOS 15 Sequoia or newer
- Xcode 16+
- Accessibility permission (granted on first launch — required for the click detection to work)

## Build & run

```bash
git clone https://github.com/daveonkels/keyboardy-mac.git
cd keyboardy-mac
open Keyboardy/Keyboardy.xcodeproj
# Build & run the Keyboardy scheme in Xcode (⌘R)
```

On first launch the app will prompt for Accessibility permission. Grant it in **System Settings → Privacy & Security → Accessibility**, then relaunch.

The browser extensions live under `Extension/` (`chrome/` and `firefox/`) and load as unpacked extensions for development.

## Roadmap

The high-level plan lives in [`PLAN.md`](./PLAN.md). Current state is mid-Phase 2 — the core detection loop works end-to-end and the HUD has been redesigned with the glassmorphic + entry/exit animations pass. Still ahead: onboarding, free/pro gating, alpha distribution.

## Repository layout

```
keyboardy-mac/
├── Keyboardy/              Xcode project (main app + native messaging host)
├── Extension/              Browser extension (chrome, firefox, shared)
├── archive/                Pre-spike research: market, competitive, product plan
└── PLAN.md                 Phased build plan, current source of truth
```
