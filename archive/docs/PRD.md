# Product Requirements Document: Keyboardy

**Version**: 1.0.0
**Last Updated**: 2026-02-20
**Status**: Draft
**Owner**: Product Manager
**Platform**: macOS 14.0 (Sonoma)+

---

## 1. Product Overview

### 1.1 Vision Statement

Keyboardy is a native macOS app that transforms how users learn keyboard shortcuts by observing their actual behavior and coaching them at precisely the right moment. Unlike static shortcut reference tools or disconnected training apps, Keyboardy integrates into the user's real workflow — watching when they reach for the mouse for an action that has a keyboard shortcut, tracking the pattern, and presenting an elegant glassmorphic HUD reminder only when that mouse-over-keyboard habit exceeds a threshold. It's the keyboard coach that learns your habits and teaches what matters.

### 1.2 Target Audience

**Primary**: Mac developers (12-15M on macOS) — already keyboard-aware but still mouse-dependent for many IDE/browser/terminal actions. High willingness to pay for productivity tools.

**Secondary**: Mac designers (2-5M) — heavy mouse users with complex shortcut sets in Figma, Sketch, and Adobe apps. High potential for efficiency gains.

**Tertiary**: Knowledge workers — broader Mac user base using browser, email, Slack, Notion, spreadsheets. Least keyboard-aware but largest potential audience.

### 1.3 Success Metrics

- **Downloads**: 2K-5K total users in first 3 months
- **Paying users**: 250-500 Pro subscribers by month 6
- **Retention**: Day 7 retention > 40%, Day 30 retention > 20%
- **Engagement**: Users interact with HUD notifications at least 5x/day
- **Efficiency improvement**: Average keyboard-to-mouse ratio improves by 10% over 30 days for active users
- **Crash-free rate**: > 99.5%
- **App Store rating**: > 4.5 stars

---

## 2. User Personas

### 2.1 Primary Persona: Dev Dan

**Demographics**:
- Age: 25-40
- Occupation: Software developer (macOS)
- Tech savviness: High
- Location: US, Europe, Asia-Pacific (remote-heavy)

**Pain Points**:
1. Knows Xcode/VS Code has hundreds of shortcuts but only uses ~20 regularly — forgets the rest within days of learning them
2. Reflexively clicks Edit > Find and Replace instead of Cmd+Shift+H despite knowing the shortcut exists
3. Tried Mouseless in 2021 but it was Electron-based, felt heavy, and its shortcut database went stale
4. Has no visibility into his actual mouse-vs-keyboard habits — can't measure improvement

**Goals**:
1. Reduce time spent reaching for the mouse during coding sessions
2. Commit the top 20-30 shortcuts he actually needs to muscle memory
3. Measurably improve coding efficiency over time

**Typical Day**:
Dan opens Xcode at 9am, switches between IDE, Terminal, Chrome DevTools, and Slack throughout the day. He clicks menu items 50-100 times that have keyboard equivalents. He "knows" many shortcuts but defaults to the mouse out of habit.

**Quote**: "I know Cmd+Shift+O opens Quick Open, but my hand reaches for File > Open Quickly anyway. I need something that catches me in the act."

### 2.2 Secondary Persona: Designer Dani

**Demographics**:
- Age: 25-35
- Occupation: UI/UX Designer
- Tech savviness: Medium-High
- Location: US, Europe

**Pain Points**:
1. Figma has 100+ shortcuts but she only knows the basics (V, F, R, T)
2. Constantly right-clicks for alignment, grouping, and layer operations
3. ShortcutFoo costs $8/mo and is web-based — disconnected from her actual Figma workflow

**Goals**:
1. Learn Figma shortcuts organically while designing
2. Reduce repetitive mouse actions for common operations
3. Impress colleagues with keyboard fluency

**Quote**: "I'd love to learn Figma shortcuts but I don't want to study flashcards. I want something that teaches me while I work."

### 2.3 User Journey Map

**Current State** (Before Keyboardy):
1. User clicks menu item to perform an action (e.g., Edit > Paste Special)
2. Briefly notices the shortcut printed next to the menu item (Cmd+Shift+V)
3. Thinks "I should remember that" — forgets within minutes
4. Repeats this cycle dozens of times daily with no feedback loop
5. Has no idea which actions they mouse-click most frequently

**Future State** (With Keyboardy):
1. User clicks menu item as usual — Keyboardy silently logs it
2. After user clicks the same action via mouse 5+ times with >70% mouse rate, Keyboardy shows a glassmorphic HUD: "You've used Paste Special via mouse 8 out of 10 times. Try: Cmd+Shift+V"
3. User starts using the keyboard shortcut — Keyboardy tracks the improvement
4. HUD frequency decreases as keyboard usage increases
5. Menu bar scorecard shows "78% keyboard efficiency today — up 12% this week"

---

## 3. Features & Requirements

### 3.1 Core Features (MVP - Must Have)

#### Feature 1: Shortcut Sniffer

**Priority**: P0 (Critical)
**Complexity**: Medium
**Estimated Effort**: 2 weeks

**User Story**:
As a Mac user, I want Keyboardy to automatically discover all keyboard shortcuts from any app's menu bar, so that I don't have to rely on stale databases or manually configure shortcuts.

**Acceptance Criteria**:
```gherkin
Given the user has granted Accessibility permissions
When the user opens any application with a menu bar
Then Keyboardy reads all menu items and their associated keyboard shortcuts via AXUIElement API

Given a menu item has a keyboard shortcut (e.g., Cmd+C for Copy)
When Keyboardy scans the menu bar
Then the shortcut is stored with the action name, app bundle ID, and modifier key combination

Given an app updates its menu structure (new shortcuts added)
When the user activates that app
Then Keyboardy re-scans and discovers the new shortcuts automatically

Given a menu item has no keyboard shortcut
When Keyboardy scans the menu bar
Then that item is logged but not used for HUD triggers
```

**Description**:
The Shortcut Sniffer uses the macOS Accessibility API (`AXUIElement`, `AXMenuItemCmdChar`, `AXMenuItemCmdModifiers`) to dynamically read every menu item and its associated keyboard shortcut from the active application's menu bar. This eliminates the need for curated, static shortcut databases (the approach used by dead competitors Mouseless and ShortcutFoo). Shortcuts are always current because they come directly from the running app.

**Dependencies**:
- macOS Accessibility permission granted by user
- `AXUIElement` API access

**Success Metrics**:
- Discovery accuracy: > 95% of menu-bar shortcuts correctly identified
- Scan time: < 500ms per application menu bar

**Edge Cases**:
- App has no menu bar (e.g., some menu bar-only utilities): Skip gracefully
- Menu bar items use non-standard shortcut representations: Log and skip
- App uses dynamic menus that change based on context: Re-scan on app activation
- Sandboxed apps that restrict Accessibility API: Degrade gracefully, log limitation

---

#### Feature 2: Behavior Tracker

**Priority**: P0 (Critical)
**Complexity**: High
**Estimated Effort**: 3 weeks

**User Story**:
As a Mac user, I want Keyboardy to silently track when I use the mouse for actions that have keyboard shortcuts, so that it can learn my personal habits and identify where I'd benefit most from learning shortcuts.

**Acceptance Criteria**:
```gherkin
Given Keyboardy is running in the background
When the user clicks on a menu item that has an associated keyboard shortcut
Then Keyboardy logs the action as a "mouse event" in the per-app action ledger

Given the user performs the same action using the keyboard shortcut
When Keyboardy detects the keyboard shortcut via CGEvent tap
Then Keyboardy logs the action as a "keyboard event" in the per-app action ledger

Given multiple actions are tracked for the same app
When the user checks the action ledger
Then each action shows: action name, total count, mouse count, keyboard count, mouse rate percentage

Given the user has been using an app for 7 days
When reviewing their behavior data
Then Keyboardy identifies the top 10 actions with highest mouse-rate and frequency
```

**Description**:
The Behavior Tracker runs a `CGEvent` tap in the background to intercept mouse clicks globally. When a click lands on a menu item, Keyboardy correlates it with the menu item's action name and checks if a keyboard shortcut exists. If so, it logs a "mouse event." When the user presses a keyboard shortcut that matches a tracked action, it logs a "keyboard event." This creates a per-app action ledger — a personal usage profile that powers the smart HUD.

**Dependencies**:
- Shortcut Sniffer (must know which actions have shortcuts)
- CGEvent tap permission (requires Accessibility)
- SwiftData for persistent storage

**Success Metrics**:
- Tracking accuracy: > 90% of menu-bar mouse clicks correctly attributed to an action
- Background CPU usage: < 2% average
- Battery impact: Negligible (< 1% over 8 hours)

**Edge Cases**:
- User clicks a menu item that was added since last scan: Trigger re-scan, then log
- User uses a global shortcut (not menu-based): Track if shortcut matches a known action
- User clicks menu but then cancels (Escape): Do not log as mouse event
- Rapid repeated clicks: Debounce to 100ms to avoid double-counting
- App is in background while shortcut is pressed: Attribute to correct app

---

#### Feature 3: Smart HUD

**Priority**: P0 (Critical)
**Complexity**: Medium
**Estimated Effort**: 2 weeks

**User Story**:
As a Mac user, I want to see an elegant glassmorphic notification showing me the keyboard shortcut I should have used, so that I can learn shortcuts at the moment of action without leaving my workflow.

**Acceptance Criteria**:
```gherkin
Given the user's mouse rate for a specific action exceeds the configured threshold (default: 70%)
And the action has been performed at least the minimum count (default: 5 times)
And the cooldown period has elapsed since the last HUD for this action (default: 30 minutes)
When the user performs the action via mouse again
Then a glassmorphic HUD appears showing: action name, keyboard shortcut, and current mouse rate

Given the HUD is displayed
When 4 seconds elapse (default auto-dismiss)
Then the HUD fades out gracefully

Given the HUD is displayed
When the user presses Escape or clicks the HUD dismiss button
Then the HUD dismisses immediately

Given the user has improved their keyboard rate for an action to below the threshold
When the action is performed
Then no HUD is shown (the user has learned the shortcut)
```

**Description**:
The Smart HUD is a glassmorphic overlay (NSPanel with NSVisualEffectView) that appears when the threshold logic triggers. It shows the action name, the keyboard shortcut they should use, and their current mouse-rate percentage. The HUD is designed to feel helpful, not nagging — it only appears when the data supports it, respects cooldowns, and celebrates improvement.

**Dependencies**:
- Behavior Tracker (provides mouse-rate data)
- Threshold Logic (determines when to trigger)

**Success Metrics**:
- User satisfaction: < 10% of users disable HUD in first week
- Learning effectiveness: Actions shown in HUD see 20%+ keyboard-rate improvement within 2 weeks
- Performance: HUD appears within 200ms of trigger, no UI jank

**Edge Cases**:
- User is in a fullscreen app (e.g., presentation mode): Suppress HUD
- Multiple HUDs would trigger simultaneously: Queue and show one at a time with spacing
- User is typing actively: Suppress HUD to avoid distraction
- HUD would overlap with active input area: Position dynamically to avoid overlap
- Screen recording is active: HUD still shows (it's part of the user's workflow)

---

#### Feature 4: Threshold Logic Engine

**Priority**: P0 (Critical)
**Complexity**: Medium
**Estimated Effort**: 1 week

**User Story**:
As a Mac user, I want Keyboardy to only show me shortcut reminders when I genuinely need them, not for every single mouse click, so that the notifications feel earned and relevant rather than nagging.

**Acceptance Criteria**:
```gherkin
Given an action's mouse rate, action count, and last HUD timestamp
When evaluating whether to show a HUD
Then the HUD triggers ONLY when ALL conditions are met:
  - mouse_rate > threshold (default 70%, configurable 50-90%)
  - action_count > minimum (default 5, configurable 3-20)
  - time_since_last_hud > cooldown (default 30 min, configurable 10 min - 4 hours)

Given the user changes threshold settings
When the next evaluation occurs
Then the new thresholds are applied immediately

Given an action's mouse rate drops below the threshold
When the user performs that action
Then no HUD is triggered, confirming the user has learned the shortcut
```

**Description**:
The Threshold Logic Engine evaluates three conditions before triggering a HUD: the mouse-rate must exceed a configurable percentage, the action must have been performed enough times to establish a pattern, and a cooldown period must have elapsed since the last HUD for that action. This three-part gate ensures HUDs feel earned and relevant — never spammy.

**Dependencies**:
- Behavior Tracker (provides real-time metrics)

**Success Metrics**:
- False positive rate: < 5% (HUDs for actions the user doesn't actually repeat)
- User satisfaction with HUD frequency: > 80% report "about right" in feedback

**Edge Cases**:
- Action count resets daily vs. cumulative: Use rolling 7-day window
- User hasn't used an app in weeks: Reset action counts for that app after 30 days of inactivity
- First launch: No HUDs until sufficient data collected (minimum 1 hour of tracking)

---

#### Feature 5: Menu Bar Status

**Priority**: P1 (High)
**Complexity**: Low
**Estimated Effort**: 1 week

**User Story**:
As a Mac user, I want to see my keyboard efficiency at a glance in the menu bar, so that I can track my improvement without opening the full app.

**Acceptance Criteria**:
```gherkin
Given Keyboardy is running
When the user looks at the menu bar
Then a Keyboardy icon shows with today's keyboard efficiency percentage (e.g., "⌨️ 72%")

Given the user clicks the menu bar icon
When the menu opens
Then it shows:
  - Today's efficiency score
  - Trend (up/down arrow vs. yesterday)
  - Top 3 shortcuts to learn (highest mouse-rate actions)
  - Quick access to Settings
  - Quick access to Quit
```

**Description**:
A persistent menu bar item that provides at-a-glance efficiency stats. The percentage represents `keyboard_actions / total_actions * 100` for the current day. The dropdown menu shows trend data and the top opportunities for improvement.

**Dependencies**:
- Behavior Tracker (provides aggregate stats)

**Success Metrics**:
- Menu bar icon visible and correct at all times
- Efficiency calculation updates within 5 seconds of an action

**Edge Cases**:
- No data yet (first launch): Show "⌨️ --%" with "Start using apps to track your efficiency"
- User has 100% keyboard rate: Show celebration message
- Multiple displays: Menu bar icon on primary display

---

#### Feature 6: Settings & Configuration

**Priority**: P1 (High)
**Complexity**: Low
**Estimated Effort**: 1 week

**User Story**:
As a Mac user, I want to customize how Keyboardy behaves, so that it fits my workflow and preferences.

**Acceptance Criteria**:
```gherkin
Given the user opens Settings
When viewing the General tab
Then they can configure:
  - Launch at login (toggle)
  - Show menu bar icon (toggle)
  - HUD position (top-right, top-left, bottom-right, bottom-left, center)
  - HUD size (small, medium, large)
  - HUD auto-dismiss duration (2-10 seconds, slider)

Given the user opens Settings
When viewing the Thresholds tab
Then they can configure:
  - Mouse rate threshold (50-90%, slider)
  - Minimum action count (3-20, stepper)
  - Cooldown period (10 min - 4 hours, dropdown)

Given the user opens Settings
When viewing the Apps tab
Then they can:
  - See a list of all tracked apps
  - Enable/disable tracking per app (toggle)
  - See per-app efficiency scores
  - Reset data for a specific app

Given the user changes any setting
When the setting is saved
Then it takes effect immediately without requiring app restart
```

**Description**:
A native SwiftUI Settings window with tabbed navigation. All preferences are stored in UserDefaults and take effect immediately. Per-app toggles allow users to exclude apps they don't want tracked (e.g., games, media players).

**Dependencies**:
- None (standalone feature, but informs Behavior Tracker and HUD behavior)

**Success Metrics**:
- Settings changes are persisted across app restarts
- All toggles take effect within 1 second

**Edge Cases**:
- User disables all apps: Show warning that no tracking will occur
- User resets all data: Require confirmation dialog, then clear SwiftData store
- Settings window open during HUD trigger: HUD still shows (Settings is a separate window)

---

### 3.2 Deferred Features (Post-MVP - Phase 2)

**Feature: Keyboard Efficiency Scorecard (v1.1)**
- Detailed analytics dashboard with per-app breakdown, daily/weekly/monthly trends, top improved shortcuts, and "shortcuts learned" counter
- **Rationale**: MVP focuses on core learning loop; analytics are a retention feature for engaged users

**Feature: Web Leaderboard (v1.1)**
- Public website with anonymized user profiles (avatar + chosen name), weekly/monthly efficiency rankings, shareable profile cards
- Acts as promotional mechanism for the app
- **Rationale**: Requires backend infrastructure; MVP is local-first

**Feature: Spaced Repetition (v1.1)**
- After a shortcut hasn't been used in X days, surface a gentle reminder to practice it
- **Rationale**: Enhances retention but requires sufficient behavioral data first

**Feature: Focused Learning Sessions (v1.2)**
- "Learn Figma shortcuts in 10 minutes" — curated drill sessions based on user's worst-performing shortcuts
- Interactive: show action name, user types the shortcut
- **Rationale**: Requires interaction patterns beyond passive HUD; defer to post-MVP

**Feature: Toolbar Button Mapping (v1.2)**
- Extend beyond menu bar to detect toolbar button clicks and map them to equivalent shortcuts
- **Rationale**: Technically complex — menu bar is well-supported by Accessibility API, toolbar buttons are less standardized

**Feature: Export/Share Efficiency Reports (v1.2)**
- Export weekly efficiency reports as PDF or share via email/social
- **Rationale**: Nice-to-have for engaged users; not core to learning loop

**Feature: Setapp Distribution (v1.1)**
- Publish to Setapp marketplace for curated discovery among Mac power users
- **Rationale**: Good distribution channel but requires separate build/licensing integration

---

## 4. User Flows

### 4.1 Onboarding Flow

**Goal**: Guide new user through Accessibility permission grant and first-use experience

**Steps**:
1. **Welcome Screen**
   - Show: App icon, "Your keyboard coach" tagline, value proposition
   - Actions: [Get Started]
   - Note: No account creation required (local-first)

2. **Accessibility Permission**
   - Show: Explanation of why Accessibility access is needed ("Keyboardy needs to read menu shortcuts and track mouse clicks")
   - Show: Visual guide showing System Settings > Privacy & Security > Accessibility
   - Actions: [Open System Settings] [I've Already Granted Access]
   - Validation: Check `AXIsProcessTrusted()` — if false, show reminder

3. **Permission Verified**
   - Show: Success confirmation "You're all set!"
   - Show: Brief explanation of what happens next: "Keyboardy will run silently in the background. After learning your habits, it'll start showing shortcut suggestions."
   - Actions: [Start Using Keyboardy]

4. **First-Use State**
   - Menu bar icon appears with "⌨️ --%"
   - No HUDs shown yet (insufficient data)
   - After ~1 hour of normal usage, first HUD may appear

**Success Criteria**: User completes onboarding and grants Accessibility permission within first session

---

### 4.2 Core Feature Flow: HUD Learning Loop

**Entry Points**:
- From: Any application where user clicks a menu item
- Trigger: Mouse click on menu item that has keyboard shortcut + threshold conditions met

**Happy Path**:
1. User clicks "Edit > Find and Replace" in VS Code (mouse event logged)
2. Behavior Tracker notes this is the 8th mouse click for this action, mouse rate is 80%
3. Threshold Logic confirms: 80% > 70% threshold, 8 > 5 minimum count, cooldown elapsed
4. Smart HUD appears: "Find and Replace — Try: Cmd+Shift+H (80% mouse rate)"
5. HUD auto-dismisses after 4 seconds
6. Next time user presses Cmd+Shift+H, Behavior Tracker logs it as keyboard event
7. Mouse rate drops to 70%, then 60% — HUD stops triggering for this action

**Alternative Paths**:
- If user dismisses HUD early (Escape): Logged, cooldown still applies
- If user is in fullscreen: HUD suppressed, next trigger after leaving fullscreen
- If multiple HUDs would trigger: Queue, show one at a time

**Exit Points**:
- Success: User's mouse rate for the action drops below threshold (shortcut learned)
- Ongoing: User's mouse rate stays above threshold (continue showing HUD periodically)
- Opt-out: User disables HUD for that specific app in Settings

---

### 4.3 Core Feature Flow: Menu Bar Check-In

**Entry Points**:
- From: Click on Keyboardy menu bar icon
- Trigger: User wants to check efficiency

**Happy Path**:
1. User clicks menu bar icon
2. Dropdown shows: "Today: 72% ↑5%"
3. Shows top 3 suggestions: "Learn these shortcuts to improve:"
   - "Paste Special (Cmd+Shift+V) — 90% mouse rate"
   - "Find in Files (Cmd+Shift+F) — 85% mouse rate"
   - "Toggle Sidebar (Cmd+B) — 82% mouse rate"
4. User sees progress and feels motivated

**Exit Points**:
- Click away: Dropdown closes
- Click "Settings": Opens Settings window
- Click "Quit": Quits Keyboardy

---

### 4.4 Error States & Edge Cases

| Scenario | User Experience | System Behavior |
|----------|----------------|-----------------|
| Accessibility not granted | "Keyboardy needs Accessibility access to work. [Open System Settings]" | Check `AXIsProcessTrusted()` on launch, show onboarding if false |
| No menu bar detected | Silent — no tracking for that app | Log app as "no menu bar", skip scanning |
| App uses non-standard menus | Some shortcuts may not be detected | Log limitation, still track what's detectable |
| CGEvent tap fails | "Keyboardy can't track mouse events. Try restarting." | Attempt to re-establish tap, notify user if persistent |
| Very high CPU usage | Reduce scan frequency | Implement adaptive throttling if CPU > 5% |
| Corrupted SwiftData store | "Keyboardy encountered a data error. Reset data?" | Offer reset option, create backup before clearing |

---

## 5. Non-Functional Requirements

### 5.1 Performance

- **Launch Time**: Menu bar agent cold launch < 1 second
- **HUD Appearance**: < 200ms from trigger to visible
- **Menu Bar Scan**: < 500ms per application
- **Background CPU**: < 2% average, < 5% peak during menu scanning
- **Memory Usage**: < 50MB resident, < 100MB peak
- **Battery Impact**: < 1% over 8-hour workday
- **Data Storage**: < 50MB for 6 months of usage data

### 5.2 Security & Privacy

- **Data Location**: All behavioral data stored locally in SwiftData — never leaves the Mac
- **No Network Requirement**: Core features work entirely offline (no backend for v1.0)
- **No Analytics**: No telemetry, no tracking, no analytics SDKs in v1.0
- **Privacy Manifest**: Complete PrivacyInfo.xcprivacy declaring Accessibility API usage
- **Transparency**: Settings shows exactly what data is collected and stored
- **Data Deletion**: User can reset all data per-app or globally from Settings

### 5.3 Accessibility

- **VoiceOver**: All settings UI elements have proper labels
- **Keyboard Navigation**: Full keyboard support in Settings window
- **Dynamic Type**: Respect system text size settings where applicable
- **Reduced Motion**: Respect system setting — use fade instead of slide for HUD
- **Note**: The HUD itself is inherently a visual notification. Consider adding an optional audio cue for accessibility.

### 5.4 Localization

- **Launch Language**: English (US)
- **Future Languages**: Planned for v1.2 (German, Japanese, Chinese, Spanish)
- **Considerations**: Shortcut key names are locale-dependent (e.g., Cmd vs. Befehl)

### 5.5 Platform Requirements

- **macOS Version**: Minimum macOS 14.0 Sonoma
- **Architecture**: Universal binary (Apple Silicon + Intel)
- **Permissions**: Accessibility access required
- **Dark Mode**: Full support (HUD adapts to system appearance)
- **App Size**: Target < 10MB download, < 25MB installed

---

## 6. Out of Scope

**Explicitly NOT included in MVP**:
- iOS/iPadOS version — macOS only
- Web dashboard or cloud sync — local-first only
- Toolbar button tracking — menu bar actions only
- Game Center or any Apple framework leaderboard
- Curated shortcut databases — dynamic discovery only
- Auto-key remapping or shortcut creation
- Windows or Linux support
- Team/enterprise features

**Rationale**: MVP focuses on the core learning loop (discover → track → nudge → learn) with minimal surface area. All deferred features enhance but are not essential to this loop.

---

## 7. Technical Considerations

### 7.1 Key macOS APIs

| API | Purpose | Risk Level |
|-----|---------|------------|
| `AXUIElement` / Accessibility API | Read menu bar shortcuts from any app | Low — well-documented, used by KeyCue/KeyClu |
| `AXMenuItemCmdChar` / `AXMenuItemCmdModifiers` | Extract specific shortcut key + modifiers | Low — standard Accessibility attributes |
| `CGEvent` tap | Intercept mouse clicks globally | Low — requires Accessibility permission |
| `NSPanel` / `NSVisualEffectView` | Glassmorphic HUD overlay | Low — standard AppKit |
| SwiftData | Persist behavioral data locally | Medium — relatively new framework |
| `NSStatusItem` | Menu bar icon and dropdown | Low — well-established API |

### 7.2 Data Models (High-Level)

**Core Entities**:
- **TrackedApp**: Bundle ID, display name, last scan date, enabled/disabled, icon
- **ShortcutAction**: Action name (e.g., "Find and Replace"), menu path, shortcut key combo, associated app
- **ActionEvent**: Timestamp, event type (mouse/keyboard), associated action, associated app
- **UserPreferences**: Thresholds, HUD settings, per-app toggles

**Relationships**:
- TrackedApp has many ShortcutActions
- ShortcutAction has many ActionEvents
- ActionEvent belongs to ShortcutAction and TrackedApp

### 7.3 API Requirements

**v1.0**: No backend API required. All data is local.

**v1.1** (Web Leaderboard):
- `POST /api/v1/scores` — Submit anonymized efficiency score
- `GET /api/v1/leaderboard` — Fetch top scores
- `POST /api/v1/profiles` — Create anonymized profile (avatar, display name)
- `GET /api/v1/profiles/:id` — Fetch profile

---

## 8. Competitive Context

### 8.1 Key Competitors

| Competitor | Position | Key Strength | Key Weakness |
|------------|----------|--------------|--------------|
| KeyCue 11 ($39.99) | Market leader (reference) | 20+ years of development, comprehensive menu scanning | No behavioral learning, no training, reference-only |
| KeyClu (free) | Free CheatSheet replacement | Free, open source (BSD-3), actively maintained | No training, no analytics, no behavior tracking |
| Mouseless ($20, dead) | Best training UX (was) | Interactive drills, per-app training | Discontinued 2022, Electron, stale static database |
| ShortcutFoo ($8/mo) | Web-based trainer | Spaced repetition, broad app coverage | Web-only, static DB, disconnected from macOS workflow |
| Hotkey EVE (dead) | Closest concept to Keyboardy | Passive shortcut nudges on mouse usage | Abandoned since 2013, Intel-only, 4 app support |

### 8.2 Differentiation Strategy

**Our Positioning**: "The keyboard coach that learns your habits" — not a shortcut reference tool (KeyCue), not a flashcard app (ShortcutFoo), but a personalized behavioral trainer integrated into your actual workflow.

**Key Differentiators**:
1. **Behavioral learning from individual usage** — no competitor does this
2. **Dynamic shortcut discovery** — always current, no stale databases
3. **Threshold-based smart notifications** — HUDs feel earned, not nagging
4. **Per-app action ledger** — personal usage analytics no one else provides

### 8.3 Feature Gaps We're Filling

- **Behavioral learning**: Nobody tracks individual mouse-vs-keyboard habits to personalize shortcut training
- **Dynamic + Training**: No existing product combines real-time shortcut discovery with active training
- **Modern native trainer**: Both training-focused competitors (Mouseless, Hotkey EVE) are dead

---

## 9. Market Context

### 9.1 Market Sizing

- **TAM** (Total Addressable Market): $81.17B — Global productivity software market
- **SAM** (Serviceable Available Market): $750M-$1.5B — macOS productivity utilities and developer tools
- **SOM** (Serviceable Obtainable Market): $17M-$75M — macOS keyboard efficiency tools (3-year horizon)

### 9.2 Market Trends

**Growth Rate**: 12-13.5% CAGR (productivity software), 16.4% CAGR (developer tools)

**Tailwinds**:
- Remote work adoption driving personal productivity tool investment
- Keyboard-first movement growing (Vim/Neovim at 38.3% developer adoption)
- Mac enterprise share growing (~23% of corporate endpoints)
- Ergonomic/RSI awareness ($2.5B ergonomic input market)

**Headwinds**:
- Subscription fatigue — users resist another monthly fee
- AI assistants may reduce need for manual shortcuts long-term
- Niche category requires education (no existing "keyboard trainer" search behavior)

### 9.3 Entry Barriers

| Barrier | Level | Our Strategy |
|---------|-------|--------------|
| Technical implementation | Low | Accessibility API is well-documented; KeyClu is open source reference |
| User acquisition | Medium | Web leaderboard as viral growth mechanism; Setapp for curated discovery |
| Category creation | High | Position as "keyboard coach" — new mental model vs. "shortcut reference" |
| Behavioral data moat | High (for us) | Once users have months of data, switching cost is significant |

### 9.4 Revenue Expectations

- **Year 1 Target**: $60K-$150K — 2K-5K paying users at $29.99/yr
- **Year 3 Target**: $450K-$900K — 15K-30K paying users
- **Path to Scale**: Organic growth via web leaderboard + Setapp distribution + developer community word-of-mouth

---

## 10. Open Questions & Decisions Needed

**Critical Decisions** (block development):

1. **Mac App Store vs. Direct Download for v1.0?**
   - Context: Accessibility entitlements may be restricted in sandboxed App Store builds. Full CGEvent tap functionality may require direct download.
   - Options: App Store only / Direct only / Both simultaneously
   - Current assumption: Direct download for v1.0 (full Accessibility API access), App Store in v1.1 after testing entitlement limitations
   - Deadline: Before development starts

2. **Free tier scope — 3 apps or unlimited with limited features?**
   - Context: Product plan says "HUD notifications for up to 3 apps" for free tier
   - Options: App limit / Feature limit (e.g., no per-app stats) / Time-limited trial
   - Current assumption: 3-app limit for free tier
   - Deadline: Before UI implementation

**Nice-to-Clarify** (doesn't block):

3. **HUD animation style**
   - Context: Glassmorphic with slide-in vs. fade-in
   - Current assumption: Fade-in (simpler, respects Reduce Motion)

4. **Data retention period**
   - Context: How long to keep action event history
   - Current assumption: 90 days rolling window, aggregated stats kept indefinitely

---

## 11. Success Criteria & Metrics

### 11.1 MVP Success Criteria

**Launch Readiness**:
- [ ] All P0 features implemented and tested
- [ ] No P0 bugs in production
- [ ] Direct download with notarization working
- [ ] Performance benchmarks met (CPU < 2%, memory < 50MB)

**User Success**:
- [ ] > 80% of users complete onboarding (grant Accessibility permission)
- [ ] > 60% of users see at least one HUD in first week
- [ ] Average HUD-triggered actions see 15%+ keyboard-rate improvement within 2 weeks
- [ ] < 15% of users disable HUD entirely in first month

**Business Success**:
- [ ] 500+ downloads in first month
- [ ] 50+ paying users in first 3 months
- [ ] Day 7 retention > 40%

### 11.2 Key Metrics to Track

**Acquisition**:
- Website visits → downloads conversion rate
- Referral source tracking (leaderboard, Hacker News, Reddit, Setapp)

**Activation**:
- Onboarding completion rate (Accessibility permission granted)
- Time to first HUD notification

**Engagement**:
- Daily keyboard efficiency score (aggregate)
- HUD notifications shown per day
- Shortcuts learned (actions where mouse rate dropped below threshold)
- Menu bar icon interactions per day

**Retention**:
- Day 1, Day 7, Day 30 retention rates
- Active days per week

**Quality**:
- Crash-free rate (target: > 99.5%)
- Background CPU usage
- User-reported issues

---

## 12. Timeline & Milestones

**Phase 1: Core Infrastructure** (Weeks 1-2)
- Week 1: Project setup, data models, Accessibility API integration (Shortcut Sniffer)
- Week 2: CGEvent tap setup, Behavior Tracker core logic

**Phase 2: Feature Implementation** (Weeks 3-5)
- Week 3: Smart HUD (glassmorphic panel, positioning, auto-dismiss)
- Week 4: Threshold Logic Engine, Menu Bar Status
- Week 5: Settings window, per-app configuration

**Phase 3: Polish & Testing** (Weeks 6-7)
- Week 6: Integration testing, performance optimization, edge case handling
- Week 7: Beta testing via direct download, bug fixes

**Phase 4: Release** (Week 8)
- Week 8: Notarization, website/landing page, launch on Hacker News / Product Hunt

---

## 13. Stakeholders

| Role | Name | Responsibility | Contact |
|------|------|---------------|---------|
| Product Owner | onk | Final decisions, priorities, development | — |
| Developer | onk | Implementation | — |
| QA | onk + beta testers | Testing | — |

---

## 14. References

- Product Development Plan: `product-plan.md`
- Market Research: `market-research.md`
- Competitive Analysis: `competitive-analysis.md`
- Technical Architecture: `docs/ARCHITECTURE.md` (next)
- UX Specification: `docs/UX_SPEC.md` (next)

---

## Appendix A: Detailed User Stories

### Shortcut Discovery Stories

**US-1**: As a user, I want Keyboardy to automatically detect shortcuts when I switch between apps, so I don't need to configure anything per-app.

**US-2**: As a user, I want Keyboardy to handle apps that change their menu structure dynamically (e.g., Xcode changes menus based on file type), so shortcuts are always current.

### Behavior Tracking Stories

**US-3**: As a user, I want Keyboardy to distinguish between intentional menu clicks (I want to mouse) and habitual menu clicks (I forgot the shortcut), so it doesn't nag me for deliberate choices.
- *Note*: v1.0 treats all menu clicks equally. v1.1 may add "snooze for this action" via HUD button.

**US-4**: As a user, I want Keyboardy to track my improvement over time, so I can see which shortcuts I've successfully committed to muscle memory.

### HUD Stories

**US-5**: As a user, I want the HUD to show me the shortcut visually with modifier key symbols (⌘⇧H not Cmd+Shift+H), so I can quickly parse the key combination.

**US-6**: As a user, I want to be able to disable HUD for specific actions I intentionally prefer to mouse-click, so Keyboardy doesn't remind me about shortcuts I've consciously chosen to ignore.

---

## Appendix B: Glossary

- **Action Ledger**: Per-app record of all tracked actions with mouse/keyboard counts
- **Behavioral Learning**: The process of observing individual user habits to personalize recommendations
- **CGEvent Tap**: macOS API for intercepting system-level input events (mouse clicks, key presses)
- **Glassmorphic**: UI design style using frosted glass effect (blur + transparency)
- **HUD (Heads-Up Display)**: The overlay notification that shows shortcut suggestions
- **Mouse Rate**: Percentage of times an action was performed via mouse vs. keyboard
- **Shortcut Sniffer**: Keyboardy's module for discovering shortcuts via Accessibility API
- **Threshold Logic**: The three-condition gate that controls when HUDs are shown

---

**Document History**:
| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0.0 | 2026-02-20 | Product Manager AI | Initial PRD created |
