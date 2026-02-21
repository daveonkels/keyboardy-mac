# UI/UX Specification: Keyboardy

**Version**: 1.0.0
**Last Updated**: 2026-02-20
**Status**: Draft
**Designer**: UX Designer AI
**Platform**: macOS 14.0 (Sonoma)+

---

## 1. Design Principles

### 1.1 Core Principles

1. **Invisible until helpful** -- Keyboardy runs silently in the background. It never interrupts the user's flow without data-driven justification. Every HUD appearance is earned through repeated behavioral signals, not arbitrary timers.

2. **Coaching, not nagging** -- The tone is that of a patient, knowledgeable coach. HUDs present shortcuts as opportunities ("Try this!"), not reprimands ("You should have used..."). Frequency is restrained; the system errs on the side of showing too few HUDs rather than too many.

3. **Glassmorphic elegance** -- The HUD uses NSVisualEffectView for a frosted-glass aesthetic that feels like a natural part of macOS. It is beautiful enough that users welcome its appearance rather than resent it.

4. **Native macOS feel** -- Every UI element follows the macOS Human Interface Guidelines. System fonts (SF Pro), native controls (toggles, sliders, steppers, dropdowns), and platform conventions (Settings window with tabs, menu bar dropdown, keyboard navigation) are used throughout. Nothing should feel like a ported iOS or Electron app.

5. **Data-driven surfaces** -- Every number, percentage, and suggestion shown to the user is computed from their actual behavioral data. There are no dummy values, no generic tips. If there is insufficient data, the UI says so honestly and explains what needs to happen.

### 1.2 Brand Personality

**From Positioning**: "Your keyboard coach -- learns your habits, teaches what matters."

**Design Expression**:
- Visual style: Clean, minimal, technically sophisticated. Generous use of whitespace. Restrained color palette anchored by a productivity blue. Glassmorphic HUD is the signature visual element.
- Tone: Supportive, encouraging, concise. Never condescending. Speaks to power users who are already smart -- just building better habits.
- Imagery: SF Symbols throughout. No illustrations, no stock photography. The interface IS the brand.

---

## 2. Information Architecture

### 2.1 App Structure

**App Type**: macOS menu bar agent (LSUIElement = true) -- NO main application window.

**Navigation Pattern**: There is no primary navigation in the traditional sense. The app surfaces through four distinct UI channels:

1. **Menu bar icon + dropdown** (always present when app is running)
2. **Smart HUD overlay** (appears contextually based on threshold logic)
3. **Settings window** (opened from menu bar dropdown or system keyboard shortcut)
4. **Onboarding window** (shown once on first launch, or when Accessibility permission is missing)

**Component Hierarchy**:
```
Keyboardy (Menu Bar Agent)
├── Menu Bar Icon (NSStatusItem)
│   └── Menu Bar Dropdown (NSMenu / MenuBarExtra)
│       ├── Efficiency Score + Trend
│       ├── Top 3 Shortcuts to Learn
│       ├── Separator
│       ├── Settings... (opens Settings window)
│       └── Quit Keyboardy
├── Smart HUD (NSPanel overlay)
│   ├── Action Name
│   ├── Shortcut Key Combination
│   ├── Mouse Rate Indicator
│   ├── Dismiss Button (x)
│   └── Auto-dismiss Timer
├── Settings Window (SwiftUI Settings scene)
│   ├── General Tab
│   │   ├── Launch at Login
│   │   ├── Menu Bar Icon Style
│   │   ├── HUD Position
│   │   ├── HUD Size
│   │   └── Auto-dismiss Duration
│   ├── Thresholds Tab
│   │   ├── Mouse Rate Threshold
│   │   ├── Minimum Action Count
│   │   └── Cooldown Period
│   └── Apps Tab
│       ├── Tracked App List
│       ├── Per-App Enable/Disable
│       ├── Per-App Efficiency Score
│       └── Reset Data
└── Onboarding Window (NSWindow)
    ├── Welcome Screen
    ├── Accessibility Permission Screen
    ├── Permission Verified Screen
    └── Ready Screen
```

### 2.2 Screen Inventory

| Screen / Component | Purpose | Trigger | Priority |
|---------------------|---------|---------|----------|
| Onboarding: Welcome | Introduce app, convey value proposition | First launch | P0 |
| Onboarding: Accessibility | Explain and guide Accessibility permission grant | First launch / permission missing | P0 |
| Onboarding: Verified | Confirm permission, set expectations | After permission granted | P0 |
| Onboarding: Ready | Final guidance, transition to background running | After verified | P0 |
| Menu Bar Dropdown | At-a-glance efficiency stats, top shortcuts, quick actions | Click menu bar icon | P0 |
| Smart HUD | Show shortcut suggestion with behavioral context | Threshold logic trigger | P0 |
| Settings: General | Configure app behavior and HUD appearance | Menu bar > Settings | P1 |
| Settings: Thresholds | Configure when HUDs trigger | Menu bar > Settings | P1 |
| Settings: Apps | Manage tracked apps and per-app settings | Menu bar > Settings | P1 |
| Empty State: No Data | First-launch menu bar before any tracking data | Click menu bar icon (no data yet) | P1 |
| Error State: No Accessibility | Alert when Accessibility permission is revoked | App launch / runtime check | P0 |
| Error State: CGEvent Failure | Alert when event tap cannot be established | Runtime failure | P1 |

### 2.3 Navigation Flow Diagram

```
[App Launch]
     │
     ├── (First launch / no Accessibility permission)
     │        │
     │        ▼
     │   [Onboarding: Welcome]
     │        │
     │        ▼
     │   [Onboarding: Accessibility Permission]
     │        │
     │        ├── User grants permission
     │        │        │
     │        │        ▼
     │        │   [Onboarding: Verified]
     │        │        │
     │        │        ▼
     │        │   [Onboarding: Ready]
     │        │        │
     │        │        ▼
     │        │   [Menu Bar Agent Running]
     │        │
     │        └── User does not grant permission
     │                 │
     │                 ▼
     │            [Stay on Accessibility screen with guidance]
     │
     └── (Returning launch / permission already granted)
              │
              ▼
         [Menu Bar Agent Running]
              │
              ├── Click menu bar icon ──► [Menu Bar Dropdown]
              │                                │
              │                                ├── Settings... ──► [Settings Window]
              │                                └── Quit ──► [App Terminates]
              │
              └── Threshold logic fires ──► [Smart HUD] ──► auto-dismiss / user dismiss
```

---

## 3. Screen Specifications

### 3.1 Onboarding Flow

**Purpose**: Guide new users through understanding the app's value and granting the required Accessibility permission. This flow appears once on first launch, or again if the Accessibility permission is revoked.

**Window Specification**:
- Type: Standard NSWindow (not a sheet, not a panel)
- Size: 520pt wide x 440pt tall (fixed, non-resizable)
- Position: Centered on primary display
- Style: Titled window, closable (closing = quit during onboarding), no minimize/zoom
- Background: Standard window background (adapts to dark mode)

---

#### Screen 1: Welcome

**Purpose**: Introduce Keyboardy's value proposition and set the tone.

**Layout** (ASCII wireframe):
```
┌──────────────────────────────────────────────────────────┐
│                                                          │
│                                                          │
│                     [App Icon]                           │
│                      64x64pt                             │
│                                                          │
│                     Keyboardy                            │
│                                                          │
│              Your keyboard coach --                      │
│         learns your habits, teaches                      │
│                  what matters.                            │
│                                                          │
│        Keyboardy watches when you reach                  │
│        for the mouse and gently reminds                  │
│        you of the keyboard shortcut you                  │
│        could have used instead.                          │
│                                                          │
│                                                          │
│              [ Get Started ]                             │
│                                                          │
│                                                          │
└──────────────────────────────────────────────────────────┘
```

**Components**:
- **App Icon**: Centered, 64x64pt, app icon asset
- **App Name**: SF Pro Bold, 28pt, primary text color, centered
- **Tagline**: SF Pro Regular, 17pt, secondary text color, centered, max 3 lines
- **Description**: SF Pro Regular, 15pt, tertiary text color, centered, max 4 lines, 360pt max width
- **Get Started Button**: Primary button style, 200pt wide, centered

**Interactions**:
- Click "Get Started" --> Navigate to Accessibility Permission screen
- Window close button (x) --> Quit the app (show no confirmation, app cannot function without onboarding)
- No keyboard shortcut for "Get Started" (user should click intentionally)

**States**:
- Default: All elements visible, button enabled
- No alternate states (static screen)

**Accessibility**:
- VoiceOver: "Welcome to Keyboardy. Your keyboard coach. [description text]. Get Started button."
- Full Tab key navigation: Tab focuses "Get Started" button, Enter/Space activates it

---

#### Screen 2: Accessibility Permission

**Purpose**: Explain why Accessibility permission is needed and guide the user to grant it.

**Layout**:
```
┌──────────────────────────────────────────────────────────┐
│                                                          │
│                    [lock.shield]                          │
│                   SF Symbol 48pt                         │
│                                                          │
│             Accessibility Permission                     │
│                                                          │
│        Keyboardy needs Accessibility access              │
│        to read menu bar shortcuts and                    │
│        detect when you use the mouse for                 │
│        actions that have keyboard shortcuts.             │
│                                                          │
│  ┌────────────────────────────────────────────────────┐  │
│  │  1. Click "Open System Settings" below             │  │
│  │  2. Find Keyboardy in the list                     │  │
│  │  3. Toggle the switch ON                           │  │
│  │  4. Return to this window                          │  │
│  └────────────────────────────────────────────────────┘  │
│                                                          │
│            [ Open System Settings ]                      │
│                                                          │
│       [ I've Already Granted Access ]                    │
│                                                          │
└──────────────────────────────────────────────────────────┘
```

**Components**:
- **Icon**: SF Symbol `lock.shield`, 48pt, primary blue color, centered
- **Title**: SF Pro Bold, 22pt, primary text color, centered
- **Explanation**: SF Pro Regular, 15pt, secondary text color, centered, 400pt max width
- **Steps Card**: Rounded rectangle background (secondarySystemBackground), 12pt corner radius, 16pt padding. Steps in SF Pro Regular 14pt, numbered list, left-aligned within card. Card is 440pt wide, centered.
- **Open System Settings Button**: Primary button style, 240pt wide, centered
- **Already Granted Button**: Text button style (no background), secondary text color, centered below primary button

**Interactions**:
- Click "Open System Settings" --> Calls `NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)` to open System Settings directly to Privacy > Accessibility
- Click "I've Already Granted Access" --> Calls `AXIsProcessTrusted()`. If true, navigate to Verified screen. If false, show inline error: "Accessibility permission not detected. Please follow the steps above." (red text, appears below the button, fades in over 200ms)
- Window close button (x) --> Quit the app
- App observes `com.apple.accessibility.api` distributed notification to detect permission grant in real time. When detected, auto-advance to Verified screen.

**States**:
- Default: Both buttons enabled, no error shown
- Permission check failed: Inline error message visible below "Already Granted" button
- Permission detected (auto-advance): Brief checkmark animation before transitioning

**Accessibility**:
- VoiceOver: "Accessibility Permission. [explanation text]. Steps: 1. Click Open System Settings below. 2. Find Keyboardy in the list. 3. Toggle the switch on. 4. Return to this window. Open System Settings button. I've Already Granted Access button."
- Tab navigation: Tab cycles through both buttons

---

#### Screen 3: Permission Verified

**Purpose**: Confirm the user has successfully granted permission and briefly explain what happens next.

**Layout**:
```
┌──────────────────────────────────────────────────────────┐
│                                                          │
│                                                          │
│                [checkmark.circle.fill]                    │
│                 SF Symbol 56pt                           │
│                 Success green                            │
│                                                          │
│                   You're All Set!                         │
│                                                          │
│        Keyboardy will now run silently in                │
│        the background, learning your habits.             │
│                                                          │
│        After observing your workflow for a               │
│        while, it will start showing shortcut             │
│        suggestions when the data supports it.            │
│                                                          │
│       Look for the  keyboard  icon in your               │
│       menu bar -- that's your efficiency                 │
│       scorecard.                                         │
│                                                          │
│            [ Start Using Keyboardy ]                     │
│                                                          │
│                                                          │
└──────────────────────────────────────────────────────────┘
```

**Components**:
- **Checkmark Icon**: SF Symbol `checkmark.circle.fill`, 56pt, semantic success green color, centered
- **Title**: SF Pro Bold, 22pt, primary text color, centered
- **Description**: SF Pro Regular, 15pt, secondary text color, centered, 380pt max width. The word "keyboard" is replaced with an inline SF Symbol `keyboard` icon to visually indicate the menu bar icon.
- **Start Button**: Primary button style, 240pt wide, centered

**Interactions**:
- Click "Start Using Keyboardy" --> Close onboarding window, menu bar icon appears, app enters background running mode
- Keyboard shortcut: Return/Enter activates the button (it is the default button)

**States**:
- Default: All elements visible, button enabled
- Animation on appear: Checkmark icon scales from 0.5 to 1.0 with spring animation (response: 0.4, dampingFraction: 0.6)

**Accessibility**:
- VoiceOver: "You're all set! Checkmark. [description text]. Start Using Keyboardy button."
- Default button: Highlighted with Return key

---

### 3.2 Menu Bar Dropdown

**Purpose**: Provide at-a-glance efficiency stats, top shortcuts to learn, and quick access to Settings and Quit.

**Implementation**: NSMenu via MenuBarExtra (SwiftUI) or NSStatusItem with NSMenu (AppKit). The dropdown is NOT a popover -- it is a standard macOS menu dropdown for consistency with other menu bar apps.

**Menu Bar Icon**:
- SF Symbol: `keyboard` (or custom icon based on branding)
- When data available: Show efficiency percentage next to icon, e.g., `keyboard 72%`
- When no data: Show `keyboard --%`
- Icon adapts to menu bar appearance (light/dark, active/inactive)

**Layout** (with data):
```
┌─────────────────────────────────────┐
│  Today's Efficiency                 │
│  72%  ▲ 5% vs yesterday            │
├─────────────────────────────────────┤
│  Top Shortcuts to Learn             │
│                                     │
│  ⌘⇧H  Find and Replace    90%      │
│  ⌘⇧F  Find in Files       85%      │
│  ⌘B   Toggle Sidebar      82%      │
├─────────────────────────────────────┤
│  Settings...              ⌘,        │
├─────────────────────────────────────┤
│  Quit Keyboardy           ⌘Q        │
└─────────────────────────────────────┘
```

**Components**:

**Header Section**:
- "Today's Efficiency" label: SF Pro Regular, 11pt, secondary text color (menu item header style)
- Efficiency percentage: SF Pro Bold, 24pt equivalent (rendered as attributed string in menu item view), primary text color
- Trend indicator: SF Symbol `arrow.up` (green) or `arrow.down` (red) or `minus` (gray for no change), followed by percentage change text, SF Pro Regular, 12pt

**Shortcuts Section**:
- Section header "Top Shortcuts to Learn": SF Pro Regular, 11pt, secondary text color (non-interactive)
- Each shortcut row: Three columns
  - Shortcut key combination: SF Pro Mono or monospaced system font, 13pt, left-aligned, uses proper modifier symbols (see section 5.4)
  - Action name: SF Pro Regular, 13pt, primary text color
  - Mouse rate percentage: SF Pro Regular, 12pt, secondary text color, right-aligned
- Maximum 3 shortcuts shown (highest mouse-rate actions with sufficient data)
- If fewer than 3 meet threshold, show only those that qualify
- Each row is non-interactive (informational only, not clickable)

**Action Items**:
- "Settings..." menu item: Standard NSMenuItem, keyboard shortcut Cmd+, (comma)
- "Quit Keyboardy" menu item: Standard NSMenuItem, keyboard shortcut Cmd+Q

**Separator**: Standard NSMenuItem.separator() between sections

**Interactions**:
- Click menu bar icon --> Toggle dropdown open/closed
- Click "Settings..." --> Open Settings window, close dropdown
- Click "Quit Keyboardy" --> Quit the application (no confirmation dialog)
- Click outside dropdown --> Close dropdown
- Shortcut rows are not clickable (informational display only)
- Keyboard: Arrow keys navigate menu items, Return activates selected item

**States**:

**No Data (First Launch)**:
```
┌─────────────────────────────────────┐
│  Today's Efficiency                 │
│  --% No data yet                    │
│                                     │
│  Start using your apps normally.    │
│  Keyboardy is learning your         │
│  habits in the background.          │
├─────────────────────────────────────┤
│  Settings...              ⌘,        │
├─────────────────────────────────────┤
│  Quit Keyboardy           ⌘Q        │
└─────────────────────────────────────┘
```

**Partial Data (some tracking, no threshold-meeting shortcuts)**:
```
┌─────────────────────────────────────┐
│  Today's Efficiency                 │
│  72%  (first day)                   │
│                                     │
│  Still gathering data...            │
│  Keep using your apps normally.     │
├─────────────────────────────────────┤
│  Settings...              ⌘,        │
├─────────────────────────────────────┤
│  Quit Keyboardy           ⌘Q        │
└─────────────────────────────────────┘
```

**Perfect Score**:
```
┌─────────────────────────────────────┐
│  Today's Efficiency                 │
│  100%  Keyboard master!             │
├─────────────────────────────────────┤
│  Settings...              ⌘,        │
├─────────────────────────────────────┤
│  Quit Keyboardy           ⌘Q        │
└─────────────────────────────────────┘
```

**Accessibility**:
- VoiceOver: Each menu item is a standard NSMenuItem and inherits system VoiceOver support
- Custom view menu items: Provide `accessibilityLabel` for efficiency score ("Today's efficiency: 72 percent, up 5 percent versus yesterday")
- Shortcut rows: "Find and Replace, Command Shift H, 90 percent mouse rate"

---

### 3.3 Smart HUD

**Purpose**: Display a keyboard shortcut suggestion at the moment the user performs a menu action via mouse, when the threshold logic determines a reminder is warranted.

**Implementation**: NSPanel subclass with the following configuration:
- `styleMask`: [.nonactivatingPanel, .borderless]
- `level`: .floating (or .statusBar)
- `isMovableByWindowBackground`: false
- `hidesOnDeactivate`: false
- `collectionBehavior`: [.canJoinAllSpaces, .fullScreenAuxiliary]
- `backgroundColor`: .clear
- Content view wraps an NSVisualEffectView with material `.hudWindow` or `.popover`

**Positioning**:
- Default: Top-right corner of the active screen
- Configurable: Top-right, top-left, bottom-right, bottom-left, center (set in Settings)
- Offset: 20pt from screen edges
- Multi-monitor: Appears on the screen containing the active application
- Avoids overlapping the menu bar (minimum 30pt below menu bar top edge)
- Avoids overlapping the Dock (minimum 10pt above Dock if positioned at bottom)

**Size Variants**:
- Small: 280pt wide x 80pt tall
- Medium (default): 320pt wide x 100pt tall
- Large: 380pt wide x 120pt tall

**Layout** (Medium size):
```
┌──────────────────────────────────────────────┐
│ ╭────────────────────────────────────────╮   │
│ │                                    [x] │   │
│ │   Find and Replace                     │   │
│ │                                        │   │
│ │   ⌘⇧H                     80% mouse   │   │
│ │                                        │   │
│ │   [▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░░░░░░░]   │   │
│ │   auto-dismiss timer bar               │   │
│ ╰────────────────────────────────────────╯   │
└──────────────────────────────────────────────┘
  (outer box = NSPanel, inner box = NSVisualEffectView)
```

**Detailed Layout**:
```
╭────────────────────────────────────────────────╮
│                                                │
│  16pt padding                          [x]     │  <- Dismiss button, top-right
│                                                │
│  Find and Replace                              │  <- Action name
│                                                │
│  ⌘⇧H                           80% mouse      │  <- Shortcut + mouse rate
│                                                │
│  [▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░░░░░░░░░░░░░]  │  <- Auto-dismiss progress bar
│  2pt height, bottom edge, primary blue color   │
│                                                │
╰────────────────────────────────────────────────╯
```

**Components**:

**Glassmorphic Background**:
- NSVisualEffectView with material `.hudWindow`
- blendingMode: `.behindWindow`
- Corner radius: 12pt (using layer.cornerRadius)
- State: `.active` (always active appearance regardless of window focus)

**Dismiss Button** (x):
- SF Symbol `xmark`, 12pt, secondary text color
- Hit target: 24x24pt (larger than visual size for easy clicking)
- Position: Top-right corner, 12pt from edges
- Hover state: Background circle at 10% opacity

**Action Name**:
- SF Pro Semibold, 16pt (small), 18pt (medium), 20pt (large)
- Primary text color (adapts to light/dark and vibrancy)
- Single line, truncated with ellipsis if too long
- Left-aligned, 16pt from left edge

**Shortcut Key Combination**:
- SF Pro Rounded Bold, 20pt (small), 24pt (medium), 28pt (large)
- Primary brand blue color
- Uses proper macOS modifier symbols: ⌘ ⇧ ⌥ ⌃ (see section 5.4)
- Left-aligned, same indent as action name

**Mouse Rate**:
- SF Pro Regular, 13pt (small), 14pt (medium), 15pt (large)
- Secondary text color
- Format: "80% mouse" (concise)
- Right-aligned within the content area

**Auto-dismiss Timer Bar**:
- Thin horizontal bar, 2pt height, full width of content area (minus padding)
- Color: Primary brand blue, 60% opacity
- Animates from full width to 0 over the auto-dismiss duration
- Position: Bottom of HUD, 4pt from bottom edge
- When timer completes, HUD dismisses

**Interactions**:
- **Appear**: Fade in over 200ms (ease-in-out). If Reduce Motion is off, also slides in 10pt from the edge direction (e.g., slides left if positioned top-right). If Reduce Motion is on, instant appear (no animation).
- **Auto-dismiss**: Timer bar animates down. When complete, HUD fades out over 200ms.
- **Manual dismiss**: Click the (x) button --> HUD fades out immediately (100ms).
- **Escape key**: Does NOT dismiss (HUD is non-activating, does not capture keyboard input).
- **Click anywhere on HUD (except x)**: No action (HUD is non-interactive aside from dismiss).
- **Mouse hover over HUD**: Pause the auto-dismiss timer. Resume when mouse exits. This gives users more time to read if they need it.

**States**:

**Standard HUD**:
```
╭────────────────────────────────────────────────╮
│                                            [x] │
│  Find and Replace                              │
│  ⌘⇧H                           80% mouse      │
│  [▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░░░░░░░░░░░░░░░░░░░░░░░]  │
╰────────────────────────────────────────────────╯
```

**HUD with long action name (truncated)**:
```
╭────────────────────────────────────────────────╮
│                                            [x] │
│  Show Navigator > Reveal in Pro...             │
│  ⌘⇧J                           92% mouse      │
│  [▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓▓░░░░░░░░░░░░░░░░░]  │
╰────────────────────────────────────────────────╯
```

**HUD paused (mouse hovering)**:
- Timer bar animation pauses at its current position
- No other visual change (subtle -- the paused timer is the indicator)

**Suppressed states (HUD does NOT appear)**:
- User is in a fullscreen presentation (Keynote, Preview, etc.)
- User is actively typing (keyboard events detected within the last 2 seconds)
- Another HUD is already visible (queue, show next after current dismisses with 500ms gap)
- Cooldown period has not elapsed for this action
- Action's mouse rate has dropped below threshold

**Accessibility**:
- VoiceOver: The HUD is an NSPanel. It should post an `NSAccessibility.Notification.created` notification so VoiceOver announces: "Shortcut suggestion: Find and Replace. Command Shift H. 80 percent mouse rate."
- The dismiss button has accessibilityLabel: "Dismiss shortcut suggestion"
- Reduced Motion: All animations replaced with instant opacity changes
- Optional audio cue: If enabled in Settings (future), play a subtle system sound on HUD appear (e.g., `NSSound.beep` equivalent or custom gentle tone). Not in MVP but noted for future accessibility.

---

### 3.4 Settings Window

**Purpose**: Allow users to customize Keyboardy's behavior, HUD appearance, threshold logic, and per-app tracking.

**Implementation**: SwiftUI `Settings { }` scene with `TabView` using `.tabViewStyle(.automatic)` (macOS native tabbed Settings window). This produces the standard macOS Settings window with a toolbar of tab icons.

**Window Specification**:
- Type: Settings window (SwiftUI Settings scene, appears via Cmd+, or menu bar > Settings)
- Size: 500pt wide, height varies by tab content (auto-sizing)
- Position: System-managed (centered on first open, remembers position)
- Style: Standard macOS Settings window with toolbar tabs
- Resizable: No (fixed width, auto-height)

---

#### Tab 1: General

**Purpose**: Core app behavior and HUD appearance settings.

**Tab Icon**: SF Symbol `gearshape`
**Tab Label**: "General"

**Layout**:
```
┌──────────────────────────────────────────────────────────────────┐
│  [gearshape]  [slider.horizontal.3]  [app.badge]                │
│   General        Thresholds             Apps                     │
├──────────────────────────────────────────────────────────────────┤
│                                                                  │
│  Startup                                                         │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │  Launch at Login                              [  toggle  ] │  │
│  │  Show Percentage in Menu Bar                  [  toggle  ] │  │
│  └────────────────────────────────────────────────────────────┘  │
│                                                                  │
│  HUD Appearance                                                  │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │  Position           [ Top Right          ▼]                │  │
│  │  Size               ( ) Small  (o) Medium  ( ) Large       │  │
│  │  Auto-dismiss       [====●======]  4 seconds               │  │
│  └────────────────────────────────────────────────────────────┘  │
│                                                                  │
│  Behavior                                                        │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │  Pause when typing                            [  toggle  ] │  │
│  │  Pause in fullscreen apps                     [  toggle  ] │  │
│  └────────────────────────────────────────────────────────────┘  │
│                                                                  │
└──────────────────────────────────────────────────────────────────┘
```

**Components**:

**Section: Startup**
- "Launch at Login" toggle: Standard macOS toggle (SwiftUI Toggle). Bound to `SMAppService.mainApp.register()` / `unregister()`.
- "Show Percentage in Menu Bar" toggle: When off, only the keyboard icon is shown (no percentage text). Default: on.

**Section: HUD Appearance**
- "Position" dropdown: NSPopUpButton style (SwiftUI Picker with `.menu` style). Options: Top Right (default), Top Left, Bottom Right, Bottom Left, Center.
- "Size" segmented control: SwiftUI Picker with `.segmented` style. Options: Small, Medium (default), Large.
- "Auto-dismiss" slider: SwiftUI Slider, range 2-10 seconds, step 1. Label shows current value ("4 seconds"). Default: 4 seconds.

**Section: Behavior**
- "Pause when typing" toggle: When on, HUD does not appear while user is actively typing. Default: on.
- "Pause in fullscreen apps" toggle: When on, HUD does not appear when the frontmost app is in fullscreen. Default: on.

**Interactions**:
- All toggles take effect immediately (no save button)
- Slider updates value label in real time as user drags
- Dropdown selection takes effect immediately
- Segmented control selection takes effect immediately
- All values persist via UserDefaults / @AppStorage

**Accessibility**:
- All controls have proper labels: "Launch at Login, toggle, on", "HUD Position, popup button, Top Right", "Auto-dismiss duration, slider, 4 seconds"
- Tab key navigates between all controls
- Slider: Arrow keys adjust value in 1-second increments
- Segmented control: Arrow keys switch between segments

---

#### Tab 2: Thresholds

**Purpose**: Configure the sensitivity of the threshold logic that determines when HUDs appear.

**Tab Icon**: SF Symbol `slider.horizontal.3`
**Tab Label**: "Thresholds"

**Layout**:
```
┌──────────────────────────────────────────────────────────────────┐
│  [gearshape]  [slider.horizontal.3]  [app.badge]                │
│   General        Thresholds             Apps                     │
├──────────────────────────────────────────────────────────────────┤
│                                                                  │
│  Keyboardy shows shortcut suggestions when ALL                   │
│  of these conditions are met:                                    │
│                                                                  │
│  Mouse Rate Threshold                                            │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │                                                            │  │
│  │  Show HUD when mouse rate exceeds:                         │  │
│  │                                                            │  │
│  │  50%  [========●===========]  90%                          │  │
│  │                70%                                         │  │
│  │                                                            │  │
│  │  Lower = more suggestions, higher = only strong habits     │  │
│  └────────────────────────────────────────────────────────────┘  │
│                                                                  │
│  Minimum Action Count                                            │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │                                                            │  │
│  │  Action must be performed at least:                        │  │
│  │                                                            │  │
│  │  [ - ]   5 times   [ + ]                                   │  │
│  │                                                            │  │
│  │  Higher count = more confident suggestions                 │  │
│  └────────────────────────────────────────────────────────────┘  │
│                                                                  │
│  Cooldown Period                                                 │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │                                                            │  │
│  │  Wait between HUDs for the same action:                    │  │
│  │                                                            │  │
│  │  [ 30 minutes                              ▼]              │  │
│  │                                                            │  │
│  └────────────────────────────────────────────────────────────┘  │
│                                                                  │
│         [ Restore Defaults ]                                     │
│                                                                  │
└──────────────────────────────────────────────────────────────────┘
```

**Components**:

**Intro Text**: SF Pro Regular, 13pt, secondary text color. Explains that ALL conditions must be met simultaneously.

**Section: Mouse Rate Threshold**
- Slider: SwiftUI Slider, range 50-90, step 5. Continuous visual, snaps to 5% increments.
- Value label: Current value centered below slider, SF Pro Semibold, 15pt
- Help text: SF Pro Regular, 12pt, tertiary text color, below value
- Default: 70%

**Section: Minimum Action Count**
- Stepper: SwiftUI Stepper, range 3-20, step 1. Shows current value between minus and plus buttons.
- Value: SF Pro Semibold, 15pt, displayed between stepper controls
- Help text: SF Pro Regular, 12pt, tertiary text color
- Default: 5

**Section: Cooldown Period**
- Dropdown: SwiftUI Picker with `.menu` style. Options: 10 minutes, 15 minutes, 30 minutes (default), 1 hour, 2 hours, 4 hours.
- Default: 30 minutes

**Restore Defaults Button**: Text button style, secondary color. Resets all three values to defaults.

**Interactions**:
- All changes take effect immediately
- Slider: Drag to change, arrow keys for fine adjustment
- Stepper: Click +/- to increment/decrement
- "Restore Defaults": Click --> Reset all three values, no confirmation needed (non-destructive)

**Accessibility**:
- Slider: "Mouse rate threshold, 70 percent. Adjustable. Use arrow keys to change value."
- Stepper: "Minimum action count, 5. Adjustable. Use plus and minus buttons or arrow keys."
- Dropdown: "Cooldown period, 30 minutes. Popup button."
- Help text: Each help text is associated with its control via accessibilityHint

---

#### Tab 3: Apps

**Purpose**: View and manage tracked applications, toggle per-app tracking, and view per-app efficiency scores.

**Tab Icon**: SF Symbol `app.badge`
**Tab Label**: "Apps"

**Layout** (with data):
```
┌──────────────────────────────────────────────────────────────────┐
│  [gearshape]  [slider.horizontal.3]  [app.badge]                │
│   General        Thresholds             Apps                     │
├──────────────────────────────────────────────────────────────────┤
│                                                                  │
│  Tracked Applications                                            │
│                                                                  │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │  [Xcode icon]   Xcode              68%       [  toggle  ] │  │
│  ├────────────────────────────────────────────────────────────┤  │
│  │  [VS Code icon] Visual Studio Code  74%       [  toggle  ] │  │
│  ├────────────────────────────────────────────────────────────┤  │
│  │  [Chrome icon]  Google Chrome       81%       [  toggle  ] │  │
│  ├────────────────────────────────────────────────────────────┤  │
│  │  [Figma icon]   Figma               52%       [  toggle  ] │  │
│  ├────────────────────────────────────────────────────────────┤  │
│  │  [Slack icon]   Slack               90%       [  toggle  ] │  │
│  └────────────────────────────────────────────────────────────┘  │
│                                                                  │
│  Efficiency scores show keyboard-to-total action ratio           │
│  over the last 7 days. Toggle off apps you don't                 │
│  want Keyboardy to track.                                        │
│                                                                  │
│         [ Reset All Data... ]                                    │
│                                                                  │
└──────────────────────────────────────────────────────────────────┘
```

**Components**:

**App List**: SwiftUI List with `.inset(alternatesRowBackgrounds: true)` style (macOS native alternating row backgrounds).

**Each Row**:
- App icon: 24x24pt, loaded from NSWorkspace.shared.icon(forFile:) using the app's bundle path
- App name: SF Pro Regular, 14pt, primary text color, left-aligned
- Efficiency score: SF Pro Mono, 13pt, secondary text color. Color-coded: green (>= 80%), yellow/orange (50-79%), red (< 50%). Right-aligned before toggle.
- Toggle: Standard macOS toggle. On = tracking enabled, Off = tracking disabled. Default: all on.

**Help Text**: SF Pro Regular, 12pt, tertiary text color, below the list.

**Reset All Data Button**: Text button style, destructive red color. Located at bottom center.

**Interactions**:
- Toggle: Click to enable/disable tracking for that app. Takes effect immediately. When disabled, Keyboardy stops monitoring that app and no HUDs will trigger for it. Existing data is preserved (not deleted).
- Right-click on a row: Context menu with "Reset Data for [App Name]..." option
- "Reset All Data...": Click --> Show confirmation alert: "Are you sure you want to reset all tracking data? This cannot be undone." with "Cancel" and "Reset" (destructive) buttons. Reset clears the SwiftData store entirely.
- List is sorted by efficiency score (ascending -- worst efficiency first, most room for improvement)
- List scrolls if more apps than fit in the window

**States**:

**No Apps Tracked (first launch)**:
```
┌────────────────────────────────────────────────────────────┐
│                                                            │
│                   [app.dashed]                              │
│                  SF Symbol 40pt                            │
│                                                            │
│             No Apps Tracked Yet                            │
│                                                            │
│     Keyboardy will automatically detect apps               │
│     as you use them. Just work normally and                │
│     apps will appear here.                                 │
│                                                            │
└────────────────────────────────────────────────────────────┘
```

**All Apps Disabled**:
- All toggles are off
- Warning banner appears at top of list: "All apps are disabled. Keyboardy is not tracking any shortcuts." SF Pro Regular, 13pt, in a rounded rectangle with warning yellow background.

**Accessibility**:
- Each row: "Xcode, efficiency 68 percent, tracking enabled, toggle"
- Right-click context menu: Accessible via VoiceOver actions
- Reset button: "Reset all tracking data, button"
- Empty state: "No apps tracked yet. Keyboardy will automatically detect apps as you use them."

---

### 3.5 Empty States

#### 3.5.1 No Data Yet (Menu Bar Dropdown, First Launch)

Already specified in section 3.2 under "No Data (First Launch)" state.

Summary: Menu bar shows "--%" percentage. Dropdown shows encouraging message to keep using apps normally.

#### 3.5.2 No Apps Tracked (Settings > Apps Tab)

Already specified in section 3.4, Tab 3 under "No Apps Tracked" state.

Summary: Empty state with icon, friendly heading, and explanation that apps will appear automatically.

---

### 3.6 Error States

#### 3.6.1 Accessibility Permission Revoked

**Trigger**: `AXIsProcessTrusted()` returns false during runtime (user revoked permission after initial grant).

**Behavior**: Show the onboarding Accessibility Permission screen (section 3.1, Screen 2) as a modal window. The app's tracking is paused. Menu bar dropdown shows a warning item at the top: "Accessibility access required. Click to fix."

**Menu Bar Dropdown with Error**:
```
┌─────────────────────────────────────┐
│  ⚠ Accessibility access required    │
│     Click to open permission guide  │
├─────────────────────────────────────┤
│  Settings...              ⌘,        │
├─────────────────────────────────────┤
│  Quit Keyboardy           ⌘Q        │
└─────────────────────────────────────┘
```

**Interactions**:
- Click the warning row --> Open the Accessibility Permission onboarding screen
- Normal efficiency stats and shortcut suggestions are hidden

#### 3.6.2 CGEvent Tap Failure

**Trigger**: The CGEvent tap cannot be created or becomes invalid during runtime.

**Behavior**: Show a standard macOS NSAlert:
- Icon: Warning (caution triangle)
- Title: "Tracking Interrupted"
- Message: "Keyboardy can't monitor mouse events. This usually resolves by restarting the app. If the problem persists, try removing and re-adding Keyboardy in System Settings > Privacy & Security > Accessibility."
- Buttons: "Restart Keyboardy" (default), "Quit" (secondary)
- "Restart Keyboardy" terminates and relaunches the app via NSWorkspace

The menu bar dropdown shows a warning:
```
┌─────────────────────────────────────┐
│  ⚠ Tracking paused                  │
│     Mouse event monitoring failed   │
├─────────────────────────────────────┤
│  Restart Keyboardy                  │
│  Settings...              ⌘,        │
├─────────────────────────────────────┤
│  Quit Keyboardy           ⌘Q        │
└─────────────────────────────────────┘
```

#### 3.6.3 Corrupted Data Store

**Trigger**: SwiftData model container fails to load or encounters an unrecoverable error.

**Behavior**: Show a standard macOS NSAlert:
- Icon: Warning
- Title: "Data Error"
- Message: "Keyboardy encountered a problem with its data store. You can reset your data and start fresh, or quit and try again later."
- Buttons: "Reset Data" (destructive), "Quit" (default)
- "Reset Data" deletes the SwiftData store file and relaunches the app

---

## 4. Component Library (macOS-Specific)

### 4.1 Buttons

#### Primary Button (Onboarding)
**Style**:
- Background: Brand primary blue
- Text: White, SF Pro Semibold, 15pt
- Corner radius: 8pt (macOS standard is smaller than iOS)
- Height: 32pt (macOS standard control height)
- Horizontal padding: 20pt
- Min width: 100pt

**States**:
- Normal: Full color
- Pressed: Slightly darker (system handles via `.borderedProminent`)
- Disabled: 50% opacity
- Focused (keyboard): Blue focus ring (system default)

**Implementation**: SwiftUI `Button("Label") { }` with `.buttonStyle(.borderedProminent)` and `.controlSize(.large)`.

#### Secondary Button
**Style**:
- Background: Clear
- Border: 1pt, brand primary color (via `.bordered` button style with tint)
- Text: Brand primary color, SF Pro Regular, 14pt
- Corner radius: 8pt
- Height: 28pt

**Implementation**: SwiftUI `Button("Label") { }` with `.buttonStyle(.bordered)`.

#### Text Button
**Style**:
- Background: None
- Text: Brand primary color, SF Pro Regular, 13pt
- Underline: None (macOS convention)
- Cursor: Pointing hand on hover

**Implementation**: SwiftUI `Button("Label") { }` with `.buttonStyle(.plain)` and `.foregroundColor(.accentColor)`.

#### Destructive Button
**Style**:
- Background: None
- Text: System red, SF Pro Regular, 13pt
- Used for: "Reset All Data", "Delete" actions

**Implementation**: SwiftUI `Button("Label", role: .destructive) { }`.

### 4.2 Form Controls (Settings)

#### Toggle
- Standard macOS toggle (SwiftUI `Toggle`)
- Label on the left, switch on the right
- 44pt minimum row height

#### Slider
- Standard macOS slider (SwiftUI `Slider`)
- Continuous track with optional tick marks
- Value label displayed separately (not as part of slider)
- Min/max labels at slider ends

#### Stepper
- Standard macOS stepper (SwiftUI `Stepper`)
- Value displayed between increment/decrement buttons
- Label on the left

#### Picker (Dropdown)
- Standard macOS popup button (SwiftUI `Picker` with `.menu` style)
- Label on the left, dropdown on the right
- Uses NSPopUpButton natively

#### Segmented Control
- Standard macOS segmented control (SwiftUI `Picker` with `.segmented` style)
- 3-4 segments maximum
- Label above or to the left

### 4.3 List Rows (Settings > Apps)

#### App Row
**Style**:
- Height: 40pt
- Left padding: 12pt
- Components: [Icon 24x24] [12pt space] [App Name] [flex space] [Score] [12pt space] [Toggle]
- Separator: System separator between rows
- Alternating backgrounds: Enabled (macOS native)

### 4.4 Menu Items (Menu Bar Dropdown)

#### Standard Menu Item
- Standard NSMenuItem appearance
- Keyboard shortcut displayed right-aligned
- System font, system sizes

#### Custom View Menu Item
- NSMenuItem with custom view
- Used for efficiency score header and shortcut suggestions
- Must provide proper accessibility labels

### 4.5 Alert Dialogs

All alerts use standard `NSAlert` (or SwiftUI `.alert()`) with macOS-native appearance:
- Icon: App icon or warning icon (system-provided)
- Title: SF Pro Bold, system size
- Message: SF Pro Regular, system size
- Buttons: Right-aligned, rightmost button is default (highlighted)
- Destructive button: Leftmost position, red text

---

## 5. Interaction Patterns

### 5.1 HUD Lifecycle

```
[Threshold Logic Fires]
         │
         ▼
   Is HUD suppressed?  ──── Yes ──► [Queue for later / Discard]
   (typing, fullscreen,
    another HUD visible,
    cooldown active)
         │
        No
         │
         ▼
   [Create NSPanel]
         │
         ▼
   [Fade in: 200ms ease-in-out]
   [Timer bar starts animating]
         │
         ├─── Mouse enters HUD ──► [Pause timer]
         │         │
         │    Mouse exits HUD ──► [Resume timer]
         │
         ├─── User clicks (x) ──► [Fade out: 100ms] ──► [Destroy panel]
         │
         └─── Timer completes ──► [Fade out: 200ms] ──► [Destroy panel]
```

### 5.2 HUD Queue Logic

When multiple HUDs would trigger in rapid succession:
1. Show the first HUD immediately
2. Queue subsequent HUDs (max queue depth: 3)
3. After the current HUD dismisses, wait 500ms, then show the next queued HUD
4. If queue exceeds 3, drop the oldest queued HUD (least recent trigger)
5. If user dismisses a HUD manually, show the next queued HUD after 1000ms (longer gap to respect the dismissal gesture)

### 5.3 Settings Window Behavior

- Opens via Cmd+, (system standard for Settings) or from menu bar dropdown
- If already open, brings to front (does not create a second instance)
- Changes take effect immediately (no apply/save button)
- Window position is remembered between sessions
- Closing the Settings window does not quit the app (menu bar agent continues)
- The Settings window appears in the Window menu and is Cmd+W closable

### 5.4 Modifier Key Symbol Rendering

All keyboard shortcuts in the UI use standard macOS modifier symbols:

| Modifier | Symbol | Unicode |
|----------|--------|---------|
| Command | ⌘ | U+2318 |
| Shift | ⇧ | U+21E7 |
| Option | ⌥ | U+2325 |
| Control | ⌃ | U+2303 |
| Caps Lock | ⇪ | U+21EA |

**Rendering order** (matches macOS convention): ⌃ ⌥ ⇧ ⌘ [key]

Example: Control+Option+Shift+Command+H renders as: ⌃⌥⇧⌘H

The key character is always uppercase. Symbols are rendered in SF Pro Rounded Bold for visual distinction.

### 5.5 Menu Bar Icon States

| State | Icon | Text | Tooltip |
|-------|------|------|---------|
| Normal (with data) | `keyboard` | "72%" | "Keyboardy -- 72% keyboard efficiency today" |
| Normal (no data) | `keyboard` | "--%" | "Keyboardy -- No data yet" |
| Error (no accessibility) | `keyboard` + badge | "!" | "Keyboardy -- Accessibility permission required" |
| Error (event tap failed) | `keyboard` + badge | "!" | "Keyboardy -- Tracking paused" |
| Tracking paused (all apps disabled) | `keyboard` | "Paused" | "Keyboardy -- All apps disabled" |

---

## 6. Accessibility

### 6.1 VoiceOver Support

**Onboarding Window**:
- All text content is readable
- Buttons are labeled with their action ("Get Started", "Open System Settings", "I've Already Granted Access", "Start Using Keyboardy")
- Progress through screens is announced ("Step 1 of 3", etc.)

**Menu Bar Dropdown**:
- Efficiency score: "Today's efficiency: 72 percent, up 5 percent versus yesterday"
- Each shortcut row: "[Action name], [shortcut spoken as words], [mouse rate] percent mouse rate"
- Modifier symbols spoken as words: "Command Shift H" (not the Unicode symbols)
- Standard menu items inherit system VoiceOver behavior

**Smart HUD**:
- On appear: Post accessibility notification announcing the content
- Announced as: "Shortcut suggestion: [action name]. [shortcut spoken]. [mouse rate] percent mouse rate."
- Dismiss button: "Dismiss shortcut suggestion"

**Settings Window**:
- All form controls have labels, values, and hints
- Slider values are announced when changed
- Toggle states are announced ("on" / "off")
- App list rows describe all visible information

### 6.2 Keyboard Navigation

**Onboarding**:
- Tab key moves focus between interactive elements
- Return/Enter activates the focused button
- The default button (primary action) is highlighted with a blue ring

**Menu Bar Dropdown**:
- Arrow keys navigate between items (standard NSMenu behavior)
- Return activates the selected item
- Escape closes the dropdown

**Settings Window**:
- Tab key cycles through all form controls within the active tab
- Arrow keys adjust sliders and steppers
- Space bar toggles toggle switches
- Cmd+1, Cmd+2, Cmd+3 switch between tabs (if toolbar tabs support this)

**Smart HUD**:
- The HUD is non-activating (does not steal focus from the user's current app)
- The HUD does not capture any keyboard events
- This is intentional: the user should continue working; the HUD is visual-only

### 6.3 Reduced Motion

All animations respect `NSWorkspace.shared.accessibilityDisplayShouldReduceMotion`:

| Animation | Normal | Reduced Motion |
|-----------|--------|----------------|
| HUD appear | Fade in 200ms + slide 10pt | Instant appear (no animation) |
| HUD dismiss | Fade out 200ms | Instant disappear |
| HUD timer bar | Animated width decrease | Static (no animation), or instant disappear |
| Onboarding checkmark | Spring scale animation | Instant appear at full size |
| Settings changes | Standard macOS control animations | System handles (reduced) |

### 6.4 Color and Contrast

- All text meets WCAG AA contrast ratios (4.5:1 for body text, 3:1 for large text)
- The HUD uses NSVisualEffectView which automatically provides sufficient contrast via vibrancy
- Semantic colors (success green, error red, warning orange) are never used as the sole indicator -- always accompanied by text or icons
- Efficiency score color coding in the Apps list is supplemented by the numeric percentage

### 6.5 Text Sizing

- The app uses system Dynamic Type where applicable
- Settings window: Respects system text size preferences
- HUD: Uses fixed sizes per HUD size variant (Small/Medium/Large) to maintain layout integrity. Users who need larger text should select the Large HUD size.
- Menu bar dropdown: Uses system font sizes (inherits from NSMenu)

---

## 7. Dark Mode

### 7.1 Automatic Adaptation

Keyboardy fully supports macOS Dark Mode via system color tokens:

| Element | Light Mode | Dark Mode |
|---------|------------|-----------|
| Onboarding window background | System window background (light) | System window background (dark) |
| Onboarding text | .primary (black) | .primary (white) |
| Settings window | System settings appearance | System settings appearance (auto) |
| Menu bar icon | Template image (auto-adapts) | Template image (auto-adapts) |
| HUD background | NSVisualEffectView .hudWindow (light vibrancy) | NSVisualEffectView .hudWindow (dark vibrancy) |
| HUD text | .primary with vibrancy | .primary with vibrancy |
| HUD shortcut color | Brand primary blue | Brand primary blue (slightly lighter variant) |

### 7.2 HUD in Dark Mode

The glassmorphic HUD adapts automatically via NSVisualEffectView:
- Light mode: Frosted white/light glass effect
- Dark mode: Frosted dark glass effect
- The material property handles the adaptation -- no manual color switching needed
- Text uses `.labelColor` which adapts automatically
- The shortcut key combination uses the brand primary blue, which is defined with both light and dark variants in the asset catalog

### 7.3 Menu Bar Dropdown in Dark Mode

- Standard NSMenu adapts automatically to dark mode
- Custom view menu items must use semantic colors to adapt
- Trend arrow colors: Green and red are system semantic colors that maintain contrast in both modes

### 7.4 Settings in Dark Mode

- SwiftUI Settings scene adapts automatically
- All system controls (Toggle, Slider, Stepper, Picker) adapt natively
- Section backgrounds use `.secondary` system background (adapts)
- App icons in the Apps tab are loaded from the system and are already suitable for both modes

---

## 8. Edge Cases and Special Scenarios

### 8.1 Multiple Displays

- Menu bar icon: Appears on the primary display's menu bar (standard macOS behavior)
- HUD positioning: The HUD appears on the display where the active application is running. If the user's cursor and active window are on display 2, the HUD appears on display 2 in the configured position.
- Settings window: Opens on the display where the menu bar icon was clicked (or centered on primary if opened via keyboard shortcut)

### 8.2 Spaces and Full-Screen Apps

- When the user switches Spaces (Mission Control), the HUD should not persist from the previous Space. If a HUD was mid-display, it dismisses when the Space changes.
- Full-screen apps: HUD is suppressed if "Pause in fullscreen apps" is enabled (default: on). If the setting is off, the HUD can overlay full-screen apps because NSPanel with `.canJoinAllSpaces` supports this.

### 8.3 App Switching During HUD Display

- If the user switches to a different app while a HUD is visible, the HUD remains visible (it floats above all windows). The auto-dismiss timer continues normally.
- The HUD always relates to the app that was active when the threshold triggered. If the user switches apps, the HUD content does not change.

### 8.4 System Sleep / Screen Lock

- When the system sleeps or the screen locks, any visible HUD is dismissed immediately.
- On wake, no queued HUDs are replayed (stale by definition).
- Tracking resumes normally after wake.

### 8.5 First Hour of Usage

- During the first hour after onboarding, no HUDs are shown regardless of threshold conditions. This allows the app to gather baseline data without interrupting the user.
- The menu bar dropdown shows a special message: "Learning your habits... HUD suggestions will start appearing after Keyboardy has gathered enough data."
- The one-hour delay is measured as cumulative active tracking time, not wall clock time. If the user only uses their Mac for 20 minutes and then closes the lid, the remaining 40 minutes carry over to the next session.

### 8.6 Very Long Action Names

- HUD: Action names longer than 35 characters are truncated with an ellipsis. The full name is available via VoiceOver.
- Menu bar dropdown: Action names longer than 25 characters are truncated with an ellipsis.
- Settings > Apps: App names are truncated if they exceed the available width.

### 8.7 Zero Tracked Actions for an App

If an app appears in the tracked apps list but has zero actions with keyboard shortcuts (e.g., a simple utility with no menu shortcuts), it is shown with a "-" for the efficiency score and a footnote: "No keyboard shortcuts detected for this app."

### 8.8 Free Tier Limitations (3-App Limit)

When the user reaches the free tier limit:
- The 4th+ detected apps appear in the Apps tab but are grayed out with a lock icon
- Toggling a locked app shows: "Upgrade to Pro to track unlimited apps."
- HUDs only fire for the 3 enabled (unlocked) apps
- Menu bar dropdown only shows data from tracked (unlocked) apps
- A subtle "Upgrade to Pro" link appears at the bottom of the menu bar dropdown

---

## 9. Design Handoff Checklist

Before considering UX spec complete:

- [x] All screens from PRD are designed with wireframes
- [x] Empty, loading, and error states defined for all screens
- [x] All interactive elements specified (click, hover, keyboard)
- [x] Navigation flow is clear and consistent
- [x] Component library covers all UI elements used
- [x] Accessibility requirements documented (VoiceOver, keyboard navigation, Reduced Motion)
- [x] Dark mode adaptations specified
- [x] macOS-specific behavior defined (menu bar, NSPanel, Settings scene)
- [x] Edge cases and error scenarios handled
- [x] Animation and timing specified
- [x] Colors, typography, spacing all reference design system (DESIGN_SYSTEM.md)
- [x] No placeholder or "TBD" items remain

---

## Appendix A: Screen Flow Summary Table

| From | Action | To | Animation |
|------|--------|----|-----------|
| App Launch (first time) | Automatic | Onboarding: Welcome | Window appears centered |
| Onboarding: Welcome | Click "Get Started" | Onboarding: Accessibility | Slide left (within window) |
| Onboarding: Accessibility | Permission granted (detected) | Onboarding: Verified | Slide left |
| Onboarding: Accessibility | Click "Already Granted" (verified) | Onboarding: Verified | Slide left |
| Onboarding: Verified | Click "Start Using Keyboardy" | Window closes, menu bar active | Window fade out |
| Menu bar icon | Click | Menu bar dropdown | Standard NSMenu appear |
| Menu bar dropdown | Click "Settings..." | Settings window | Standard window open |
| Menu bar dropdown | Click "Quit" | App terminates | Standard quit |
| Threshold logic | Trigger | Smart HUD | Fade in 200ms |
| Smart HUD | Auto-dismiss timer complete | HUD removed | Fade out 200ms |
| Smart HUD | Click dismiss (x) | HUD removed | Fade out 100ms |
| Settings window | Cmd+W or close button | Window closes | Standard window close |

---

## Appendix B: Notification and Sound Guidance

**v1.0 (MVP)**: No system notifications and no sound effects. The HUD is purely visual.

**Future consideration**: Optional accessibility audio cue when HUD appears (a subtle, non-intrusive sound). This would be a setting in General > Accessibility section, default off.

---

**Document History**:
| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0.0 | 2026-02-20 | UX Designer AI | Initial UX specification |
