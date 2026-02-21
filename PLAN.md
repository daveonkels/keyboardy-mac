# Keyboardy — Build Plan

**Date:** 2026-02-21
**Approach:** Spike-first, ship fast, validate early

---

## Phase 0: Technical Spike (Day 1-2)
**Goal:** Prove the core technical assumption — can we reliably detect when a user clicks a menu item that has a keyboard shortcut, in real-time, across multiple apps?

- [ ] Create barebones Xcode project (macOS app, LSUIElement, no sandbox)
- [ ] Implement CGEvent tap that intercepts mouse clicks globally
- [ ] On each click, use AXUIElement to identify what was clicked
- [ ] Detect if the clicked element is a menu item
- [ ] If menu item, extract the keyboard shortcut via AXMenuItemCmdChar/AXMenuItemCmdModifiers
- [ ] Print to console: "[AppName] User clicked 'Edit > Find and Replace' — shortcut is ⌘⇧H"
- [ ] Test against: Finder, Safari, Xcode, VS Code, Terminal

**Success criteria:** Reliably detects menu item clicks + shortcuts in 4/5 test apps. If this fails, we stop and rethink the approach before writing any more code.

**Kill criteria:** If AXUIElement can't identify menu items from CGEvent click targets in real-time, or if the latency is >500ms, the passive-detection approach won't work. Pivot to on-demand scanning (like KeyCue) with a behavioral overlay.

---

## Phase 1: Walking Skeleton (Days 3-7)
**Goal:** End-to-end flow working — click a menu item, get a HUD notification showing the shortcut.

- [ ] SwiftData models: TrackedApp, ShortcutAction, ActionEvent (minimal)
- [ ] AccessibilityService: scan active app's menu bar for all shortcuts on app activation
- [ ] EventMonitorService: CGEvent tap logging mouse clicks on menu items
- [ ] BehaviorTrackingService: correlate clicks to known shortcuts, maintain counts
- [ ] HUD: basic NSPanel with NSVisualEffectView — shows action name + shortcut
- [ ] Wire it all together: click menu item → log → threshold check (hardcoded: count > 3) → show HUD
- [ ] Menu bar icon (NSStatusItem) with "Quit" option

**No settings, no onboarding, no polish.** Just the core loop working end-to-end.

---

## Phase 2: Make It Usable (Days 8-14)
**Goal:** Something you can dog-food daily without it being annoying.

- [ ] Threshold logic: mouse_rate > 70% AND count > 5 AND cooldown 30min
- [ ] HUD polish: glassmorphic appearance, auto-dismiss with timer bar, fade animation
- [ ] HUD positioning: top-right default, avoids menu bar
- [ ] HUD suppression: don't show while typing, don't show in fullscreen
- [ ] Menu bar dropdown: today's efficiency %, top 3 shortcuts to learn
- [ ] Per-app tracking: enable/disable per app
- [ ] Keyboard shortcut detection: also log when user presses a shortcut (to track improvement)
- [ ] Basic Settings window: threshold sliders, HUD position, auto-dismiss duration
- [ ] Launch at login via SMAppService

---

## Phase 3: Onboarding + Free/Pro Gate (Days 15-20)
**Goal:** A stranger can download it, set it up, and understand it.

- [ ] Onboarding flow: welcome → accessibility permission → ready
- [ ] Permission check: AXIsProcessTrusted() with guidance to System Settings
- [ ] Auto-detect permission grant (observe distributed notification)
- [ ] Free tier: unlimited tracking + menu bar stats (show the problem for free)
- [ ] Pro gate: HUD coaching + per-app analytics + threshold customization
- [ ] Empty states: no data yet, no apps tracked, permission revoked
- [ ] Error handling: CGEvent tap failure, corrupted SwiftData store

---

## Phase 4: Alpha Testing (Days 21-28)
**Goal:** 10 real users running it daily. Fix what breaks.

- [ ] Code signing with Developer ID
- [ ] Notarization via notarytool
- [ ] DMG packaging
- [ ] Distribute to 10 testers (friends, dev community contacts)
- [ ] Collect feedback on: HUD annoyance level, detection accuracy, battery impact
- [ ] Performance profiling: CPU < 2%, memory < 50MB, battery impact negligible
- [ ] Fix P0 bugs from tester feedback
- [ ] Data retention: prune ActionEvents older than 90 days

---

## Phase 5: Ship v1.0 (Days 29-35)
**Goal:** Public release via direct download.

- [ ] Landing page with download link
- [ ] Sparkle for auto-updates
- [ ] License/payment integration (LemonSqueezy or Paddle)
- [ ] Privacy policy (all data local, no telemetry)
- [ ] Final polish pass on all UI
- [ ] Launch: Hacker News Show HN, Reddit r/macapps, Twitter/X

---

## Architecture (Keep It Simple)

```
Keyboardy/
├── App/
│   ├── KeyboardyApp.swift         # @main, LSUIElement
│   ├── AppDelegate.swift          # Lifecycle
│   └── AppCoordinator.swift       # Wires services together
├── Services/
│   ├── AccessibilityService.swift # AXUIElement menu scanning
│   ├── EventMonitorService.swift  # CGEvent tap
│   ├── BehaviorTracker.swift      # Action ledger, mouse rates
│   ├── ThresholdEngine.swift      # When to show HUD
│   └── HUDPresenter.swift         # NSPanel lifecycle
├── Features/
│   ├── MenuBar/                   # NSStatusItem + dropdown
│   ├── HUD/                       # NSPanel + SwiftUI content
│   ├── Settings/                  # SwiftUI Settings scene
│   └── Onboarding/                # First-launch flow
├── Models/
│   ├── TrackedApp.swift           # SwiftData
│   ├── ShortcutAction.swift       # SwiftData
│   ├── ActionEvent.swift          # SwiftData
│   └── KeyCombo.swift             # Value type
└── Core/
    ├── Extensions/                # AX, CGEvent, NSScreen helpers
    └── DesignSystem.swift         # Colors, spacing, typography
```

- **Swift 6, strict concurrency**
- **macOS 15.0 Sequoia minimum**
- **Zero third-party deps** (except Sparkle for updates at ship time)
- **Protocol-based services** for testability
- **SwiftUI for Settings/Onboarding, AppKit for HUD/MenuBar**

---

## Key Decisions (Changed from Original Plan)

| Decision | Original | New | Why |
|----------|----------|-----|-----|
| Minimum macOS | 14.0 Sonoma | 15.0 Sequoia | Better Accessibility APIs, newer SwiftData, current user base |
| Free tier gate | 3-app limit | Unlimited tracking, gate HUD/analytics | Let users see the problem free; pay for the coaching |
| Web leaderboard | v1.1 priority | Cut entirely | Unproven growth mechanic, requires backend, distracts from core |
| Spaced repetition | v1.1 | Move to v1.1 priority (replaces leaderboard) | Proven learning science, no backend needed |
| Timeline | 8 weeks | 5 weeks to v1.0 | Spike-first removes the biggest unknown early |
| Documentation | 10 spec docs before code | This plan + code | Build it, don't describe it |

---

## What Success Looks Like

**Week 1:** Spike works. Menu item clicks detected with shortcuts in 4+ apps.
**Week 2:** Dog-fooding daily. HUD shows up at the right times, not annoying.
**Week 4:** 10 alpha testers. No crashes, battery impact negligible, detection accuracy >90%.
**Week 5:** v1.0 live. First downloads. First feedback from strangers.
**Month 3:** 50+ paying users. Retention signal. Decide whether to go full-time on this.
