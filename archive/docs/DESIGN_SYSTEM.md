# Design System: Keyboardy

**Version**: 1.0.0
**Last Updated**: 2026-02-20
**Platform**: macOS 14.0 (Sonoma)+
**Language**: Swift / SwiftUI + AppKit

---

## 1. Brand Identity

### 1.1 Brand Personality

**From Positioning**: "Your keyboard coach -- learns your habits, teaches what matters."

**Visual Expression**:
- **Technically sophisticated**: Clean layout, monospaced type for shortcuts, data-driven UI elements. The app looks like it was built by engineers for engineers.
- **Professional**: Muted color palette anchored by a single productivity blue. No playful illustrations, no gradients, no unnecessary decoration. Every pixel earns its place.
- **Minimal**: The app's primary surface (HUD) is a single card with three pieces of information. The menu bar dropdown is a standard menu. Settings are a standard tabbed window. Nothing is overdesigned.
- **Coaching**: The tone is warm and encouraging without being casual. The app celebrates progress and frames reminders as opportunities, not failures.

### 1.2 Voice and Tone

**Voice** (Consistent across all UI text):
- Concise -- every word earns its place, no filler
- Direct -- "Try: Command Shift H" not "You might want to consider using..."
- Knowledgeable -- speaks with authority about keyboard efficiency
- Respectful -- treats users as smart people building better habits

**Tone** (Varies by context):

| Context | Tone | Example |
|---------|------|---------|
| HUD suggestion | Neutral, informative | "Find and Replace -- ⌘⇧H" |
| Menu bar stats | Encouraging, factual | "72% -- up 5% vs yesterday" |
| First launch (no data) | Welcoming, patient | "Start using your apps normally. Keyboardy is learning your habits in the background." |
| Perfect score (100%) | Celebratory, brief | "Keyboard master!" |
| Error state | Calm, helpful | "Keyboardy can't monitor mouse events. Try restarting the app." |
| Settings labels | Neutral, descriptive | "Show HUD when mouse rate exceeds:" |
| Onboarding | Warm, clear | "Your keyboard coach -- learns your habits, teaches what matters." |
| Data reset confirmation | Serious, clear | "Are you sure you want to reset all tracking data? This cannot be undone." |

**Copy Guidelines**:
- Never blame the user ("You failed to...") -- always frame as the system's observation
- Never use exclamation marks in error states
- Use "Try:" before shortcuts (encouraging) not "Use:" (commanding)
- Numbers are always specific ("72%") never vague ("good", "improving")
- Avoid jargon in user-facing text. "Mouse rate" is the one domain term; define it on first encounter

---

## 2. Color Palette

### 2.1 Primary Colors

**Brand Primary** (CTAs, shortcut text in HUD, active states, links):
```swift
// Light Mode
static let brandPrimary = Color(red: 0.231, green: 0.510, blue: 0.965)  // #3B82F6

// Dark Mode
static let brandPrimaryDark = Color(red: 0.376, green: 0.588, blue: 1.0)  // #6096FF
```

This is a productivity blue -- associated with focus, efficiency, and technology. Slightly more vivid than system blue to give Keyboardy a distinct identity while remaining harmonious with macOS.

### 2.2 Semantic Colors

**Success** (Improvement trends, high efficiency scores):
```swift
// Light Mode
static let success = Color(red: 0.204, green: 0.780, blue: 0.349)  // #34C759 (System Green)

// Dark Mode
static let successDark = Color(red: 0.188, green: 0.820, blue: 0.345)  // #30D158
```

**Warning** (Medium efficiency, attention-needed states):
```swift
// Light Mode
static let warning = Color(red: 1.0, green: 0.584, blue: 0.0)  // #FF9500 (System Orange)

// Dark Mode
static let warningDark = Color(red: 1.0, green: 0.624, blue: 0.039)  // #FF9F0A
```

**Error / Destructive** (Low efficiency, errors, destructive actions, decline trends):
```swift
// Light Mode
static let error = Color(red: 1.0, green: 0.231, blue: 0.188)  // #FF3B30 (System Red)

// Dark Mode
static let errorDark = Color(red: 1.0, green: 0.271, blue: 0.227)  // #FF453A
```

### 2.3 Neutral Colors

**Backgrounds**:
```swift
// These map to macOS system colors that adapt automatically:
static let windowBackground = Color(nsColor: .windowBackgroundColor)
static let controlBackground = Color(nsColor: .controlBackgroundColor)
static let textBackgroundColor = Color(nsColor: .textBackgroundColor)

// For Settings sections and cards:
static let secondaryBackground = Color(nsColor: .controlBackgroundColor)
// Light: white / Dark: #1E1E1E (system-managed)
```

**Text**:
```swift
// Primary text
static let textPrimary = Color(nsColor: .labelColor)
// Light: near-black / Dark: near-white

// Secondary text (descriptions, help text, metadata)
static let textSecondary = Color(nsColor: .secondaryLabelColor)
// Light: 60% opacity black / Dark: 60% opacity white

// Tertiary text (placeholders, disabled states)
static let textTertiary = Color(nsColor: .tertiaryLabelColor)
// Light: 30% opacity black / Dark: 30% opacity white

// Quaternary text (decorative, very subtle)
static let textQuaternary = Color(nsColor: .quaternaryLabelColor)
```

**Borders and Separators**:
```swift
static let separator = Color(nsColor: .separatorColor)
static let gridColor = Color(nsColor: .gridColor)
```

### 2.4 HUD-Specific Colors

The HUD uses NSVisualEffectView which provides its own vibrancy context. Colors within the HUD adapt to the vibrancy material:

```swift
// These are used INSIDE the NSVisualEffectView:
static let hudText = Color(nsColor: .labelColor)  // Adapts with vibrancy
static let hudSecondaryText = Color(nsColor: .secondaryLabelColor)
static let hudShortcutText = brandPrimary  // Brand blue, always vivid
static let hudTimerBar = brandPrimary.opacity(0.6)
static let hudDismissIcon = Color(nsColor: .secondaryLabelColor)
static let hudDismissHoverBackground = Color(nsColor: .labelColor).opacity(0.1)
```

### 2.5 Efficiency Score Color Scale

Used in the Settings > Apps tab and menu bar dropdown:

```swift
/// Returns the appropriate color for a keyboard efficiency percentage
static func efficiencyColor(for percentage: Int) -> Color {
    switch percentage {
    case 80...100: return .success   // Green -- strong keyboard usage
    case 50..<80:  return .warning   // Orange -- room for improvement
    case 0..<50:   return .error     // Red -- heavy mouse dependency
    default:       return .textSecondary  // Gray -- no data
    }
}
```

### 2.6 Color Usage Guidelines

| Usage | Color | Notes |
|-------|-------|-------|
| Primary CTA buttons | Brand Primary | Onboarding "Get Started", "Open System Settings" |
| Shortcut keys in HUD | Brand Primary | Always prominent, readable |
| Active/selected states | Brand Primary | Tab selection, focused controls |
| Links | Brand Primary | "Upgrade to Pro", help links |
| Success indicators | Success Green | Trend up arrow, checkmark on verified screen |
| Decline indicators | Error Red | Trend down arrow |
| Destructive actions | Error Red | "Reset All Data", delete buttons |
| Warnings | Warning Orange | "All apps disabled" banner |
| Body text | textPrimary | All primary content |
| Help text | textSecondary | Descriptions, hints, metadata |
| Disabled text | textTertiary | Grayed-out labels |
| Backgrounds | System backgrounds | Always use semantic system colors |

### 2.7 Colors to Avoid

- Do not use brand primary as a background fill for large areas (it is an accent color)
- Do not use pure white (#FFFFFF) or pure black (#000000) for text -- always use system label colors
- Do not introduce additional brand colors beyond those defined here
- Do not hardcode hex values in views -- always reference the design tokens

---

## 3. Typography

### 3.1 Font Family

**System Font**: SF Pro (automatically used by SwiftUI and AppKit on macOS)
- SF Pro Text: Used for sizes below 20pt
- SF Pro Display: Used for sizes 20pt and above (system handles the switch)
- SF Pro Rounded: Used exclusively for keyboard shortcut symbols in the HUD

**Monospaced**: SF Mono (for efficiency percentages in data-dense contexts)

No custom fonts are required. SF Pro is optimized for macOS and provides excellent legibility at all sizes.

### 3.2 Type Scale

Based on macOS Dynamic Type (slightly different from iOS):

```swift
// Display (Onboarding, hero text)
.system(size: 28, weight: .bold)        // App name on welcome screen
.system(size: 22, weight: .bold)        // Screen titles (onboarding)

// Headings (Settings sections, HUD)
.system(size: 18, weight: .semibold)    // HUD action name (medium size)
.system(size: 15, weight: .semibold)    // Settings section headers

// Body
.system(size: 14, weight: .regular)     // Default body text (macOS standard)
.system(size: 13, weight: .regular)     // Settings labels, descriptions
.system(size: 13, weight: .medium)      // Emphasized body text

// Supporting
.system(size: 12, weight: .regular)     // Help text, hints, metadata
.system(size: 11, weight: .regular)     // Menu section headers, fine print
.system(size: 10, weight: .regular)     // Captions (very small, use sparingly)

// Shortcut Display (HUD)
.system(size: 24, weight: .bold, design: .rounded)  // Shortcut keys (medium HUD)
.system(size: 20, weight: .bold, design: .rounded)  // Shortcut keys (small HUD)
.system(size: 28, weight: .bold, design: .rounded)  // Shortcut keys (large HUD)

// Data Display
.system(size: 24, weight: .bold)        // Efficiency percentage (menu bar dropdown)
.system(.body, design: .monospaced)     // Percentage values in data tables
```

### 3.3 Type Scale by Component

| Component | Element | Font | Weight | Size |
|-----------|---------|------|--------|------|
| Onboarding | App name | SF Pro | Bold | 28pt |
| Onboarding | Tagline | SF Pro | Regular | 17pt |
| Onboarding | Description | SF Pro | Regular | 15pt |
| Onboarding | Screen title | SF Pro | Bold | 22pt |
| Onboarding | Steps text | SF Pro | Regular | 14pt |
| Onboarding | Button label | SF Pro | Semibold | 15pt |
| HUD (Medium) | Action name | SF Pro | Semibold | 18pt |
| HUD (Medium) | Shortcut keys | SF Pro Rounded | Bold | 24pt |
| HUD (Medium) | Mouse rate | SF Pro | Regular | 14pt |
| HUD (Small) | Action name | SF Pro | Semibold | 16pt |
| HUD (Small) | Shortcut keys | SF Pro Rounded | Bold | 20pt |
| HUD (Small) | Mouse rate | SF Pro | Regular | 13pt |
| HUD (Large) | Action name | SF Pro | Semibold | 20pt |
| HUD (Large) | Shortcut keys | SF Pro Rounded | Bold | 28pt |
| HUD (Large) | Mouse rate | SF Pro | Regular | 15pt |
| Menu dropdown | Section header | SF Pro | Regular | 11pt |
| Menu dropdown | Efficiency score | SF Pro | Bold | 24pt |
| Menu dropdown | Trend text | SF Pro | Regular | 12pt |
| Menu dropdown | Shortcut name | SF Pro | Regular | 13pt |
| Menu dropdown | Shortcut keys | SF Mono | Regular | 13pt |
| Menu dropdown | Mouse rate | SF Pro | Regular | 12pt |
| Settings | Tab label | SF Pro | Regular | 13pt |
| Settings | Section header | SF Pro | Semibold | 15pt |
| Settings | Control label | SF Pro | Regular | 13pt |
| Settings | Help text | SF Pro | Regular | 12pt |
| Settings | App name (list) | SF Pro | Regular | 14pt |
| Settings | Efficiency score (list) | SF Mono | Regular | 13pt |

### 3.4 Font Weight Guidelines

- **Bold**: Titles, app name, efficiency scores, keyboard shortcut symbols
- **Semibold**: Section headers, HUD action name, emphasized labels
- **Medium**: Sparingly, for slight emphasis within body text
- **Regular**: Default for all body text, labels, descriptions, help text
- Do not use Light, Thin, UltraLight, Heavy, or Black weights

### 3.5 Line Height and Spacing

macOS SwiftUI handles line height automatically. Custom adjustments:

```swift
// For multi-line descriptions (onboarding, help text):
.lineSpacing(4)  // 4pt extra between lines for readability

// For single-line labels:
// No custom line spacing needed (system default)

// Paragraph spacing (between paragraphs in descriptions):
// 12pt gap between paragraphs
```

---

## 4. Spacing System

### 4.1 Spacing Scale

**Base Unit**: 4pt (all spacing values are multiples of 4)

```swift
enum Spacing {
    /// 2pt -- Hairline spacing (icon badge offset, tight decorative spacing)
    static let xxs: CGFloat = 2

    /// 4pt -- Tight spacing (between icon and label in a row)
    static let xs: CGFloat = 4

    /// 8pt -- Small spacing (between related elements within a component)
    static let s: CGFloat = 8

    /// 12pt -- Medium spacing (between components within a section)
    static let m: CGFloat = 12

    /// 16pt -- Default spacing (card padding, standard margins)
    static let l: CGFloat = 16

    /// 20pt -- HUD edge offset from screen edges
    static let hudOffset: CGFloat = 20

    /// 24pt -- Section spacing (between Settings sections)
    static let xl: CGFloat = 24

    /// 32pt -- Large section spacing (between major groups)
    static let xxl: CGFloat = 32

    /// 48pt -- Screen-level spacing (onboarding vertical rhythm)
    static let xxxl: CGFloat = 48
}
```

### 4.2 Usage Guidelines

**Component Internal Padding**:
| Component | Top | Right | Bottom | Left |
|-----------|-----|-------|--------|------|
| HUD content area | 16pt | 16pt | 8pt | 16pt |
| Settings section | 12pt | 0pt | 12pt | 0pt |
| Settings row | 8pt | 12pt | 8pt | 12pt |
| Onboarding content | 32pt | 40pt | 32pt | 40pt |
| Steps card (onboarding) | 16pt | 16pt | 16pt | 16pt |
| Menu dropdown custom view | 8pt | 12pt | 8pt | 12pt |

**Spacing Between Elements**:
| Context | Spacing | Value |
|---------|---------|-------|
| Icon to label (same row) | xs | 4pt |
| Label to help text | xs | 4pt |
| Between list rows | s | 8pt |
| Between form controls | m | 12pt |
| Between sections | xl | 24pt |
| HUD: action name to shortcut | s | 8pt |
| HUD: shortcut to mouse rate | 0pt (same line, flex space between) | - |
| HUD: content to timer bar | m | 12pt |
| Onboarding: icon to title | m | 12pt |
| Onboarding: title to description | s | 8pt |
| Onboarding: description to button | xxl | 32pt |

**Screen Edge Margins**:
| Context | Margin |
|---------|--------|
| HUD from screen edge | 20pt |
| HUD from menu bar | 30pt minimum |
| Onboarding window content inset | 40pt horizontal, 32pt vertical |
| Settings window content | Managed by SwiftUI Settings (system standard) |

---

## 5. Iconography

### 5.1 Icon Set

**Primary**: SF Symbols (5000+ icons, native to macOS)
**Custom**: Only the app icon itself. All UI icons are SF Symbols.

### 5.2 SF Symbols Used in Keyboardy

| Symbol Name | Usage | Context |
|-------------|-------|---------|
| `keyboard` | Menu bar icon, onboarding reference | Primary app icon in menu bar |
| `gearshape` | Settings tab icon | General tab |
| `slider.horizontal.3` | Thresholds tab icon | Thresholds tab |
| `app.badge` | Apps tab icon | Apps tab |
| `lock.shield` | Accessibility permission | Onboarding screen 2 |
| `checkmark.circle.fill` | Permission verified | Onboarding screen 3 |
| `xmark` | HUD dismiss button | Smart HUD |
| `arrow.up` | Efficiency trend up | Menu bar dropdown |
| `arrow.down` | Efficiency trend down | Menu bar dropdown |
| `minus` | Efficiency no change | Menu bar dropdown |
| `exclamationmark.triangle.fill` | Error/warning states | Error alerts, warning banners |
| `app.dashed` | No apps tracked | Settings Apps tab empty state |
| `lock.fill` | Locked app (free tier) | Settings Apps tab, locked rows |
| `arrow.counterclockwise` | Reset data | Settings (future, button icon) |

### 5.3 Icon Sizes

```swift
enum IconSize {
    /// 12pt -- Inline with small text (dismiss button in HUD)
    static let small: CGFloat = 12

    /// 16pt -- Inline with body text (trend arrows in dropdown)
    static let medium: CGFloat = 16

    /// 24pt -- List row icons (app icons in Settings)
    static let large: CGFloat = 24

    /// 40pt -- Empty state illustrations
    static let xlarge: CGFloat = 40

    /// 48pt -- Onboarding feature icons
    static let xxlarge: CGFloat = 48

    /// 56pt -- Onboarding success checkmark
    static let hero: CGFloat = 56

    /// 64pt -- App icon on welcome screen
    static let appIcon: CGFloat = 64
}
```

### 5.4 Icon Rendering

```swift
// Match icon weight to surrounding text weight:
Image(systemName: "keyboard")
    .font(.system(size: 16, weight: .regular))  // Body context

Image(systemName: "checkmark.circle.fill")
    .font(.system(size: 56, weight: .light))    // Hero context
    .foregroundStyle(.green)                     // Semantic success color

// Multicolor rendering (use sparingly):
Image(systemName: "exclamationmark.triangle.fill")
    .symbolRenderingMode(.multicolor)

// Template rendering (adapts to text color):
Image(systemName: "gearshape")
    .symbolRenderingMode(.monochrome)
```

### 5.5 Menu Bar Icon

The menu bar icon uses `keyboard` SF Symbol rendered as a template image:

```swift
// NSStatusItem configuration:
statusItem.button?.image = NSImage(
    systemSymbolName: "keyboard",
    accessibilityDescription: "Keyboardy"
)
statusItem.button?.image?.isTemplate = true  // Adapts to menu bar appearance
```

The template rendering ensures the icon appears correctly in:
- Light menu bar (dark icon)
- Dark menu bar (light icon)
- Active state (highlighted when dropdown is open)

---

## 6. HUD Component Design Specifications

### 6.1 Glassmorphic Panel Structure

```
┌─── NSPanel (borderless, non-activating) ──────────────┐
│                                                        │
│   ┌─── NSVisualEffectView (.hudWindow material) ───┐  │
│   │                                                 │  │
│   │   ┌─── Content View (SwiftUI or AppKit) ────┐  │  │
│   │   │                                          │  │  │
│   │   │   [Action Name]              [Dismiss]   │  │  │
│   │   │   [Shortcut Keys]     [Mouse Rate]       │  │  │
│   │   │                                          │  │  │
│   │   │   [Timer Bar ▓▓▓▓▓▓▓▓▓░░░░░░░░░░░░░]   │  │  │
│   │   │                                          │  │  │
│   │   └──────────────────────────────────────────┘  │  │
│   │                                                 │  │
│   └─────────────────────────────────────────────────┘  │
│                                                        │
└────────────────────────────────────────────────────────┘
```

### 6.2 NSVisualEffectView Configuration

```swift
let visualEffectView = NSVisualEffectView()
visualEffectView.material = .hudWindow       // Frosted glass, optimized for floating panels
visualEffectView.blendingMode = .behindWindow // Blurs content behind the panel
visualEffectView.state = .active             // Always active appearance (even when not key)
visualEffectView.wantsLayer = true
visualEffectView.layer?.cornerRadius = 12
visualEffectView.layer?.masksToBounds = true
```

**Material alternatives** (choose based on visual testing):
- `.hudWindow` -- Optimized for HUD-style overlays. Slightly darker in light mode, lighter in dark mode. Recommended.
- `.popover` -- Similar to popover appearance. Slightly more opaque. Fallback option.
- `.menu` -- Similar to NSMenu background. Very close to system UI. Third option.

### 6.3 NSPanel Configuration

```swift
let panel = NSPanel(
    contentRect: hudFrame,
    styleMask: [.borderless, .nonactivatingPanel],
    backing: .buffered,
    defer: false
)
panel.level = .floating
panel.isOpaque = false
panel.backgroundColor = .clear
panel.hasShadow = true
panel.isMovableByWindowBackground = false
panel.hidesOnDeactivate = false
panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
panel.animationBehavior = .utilityWindow
```

### 6.4 HUD Size Specifications

| Variant | Width | Height | Action Name Font | Shortcut Font | Corner Radius |
|---------|-------|--------|-----------------|---------------|---------------|
| Small | 280pt | 80pt | 16pt Semibold | 20pt Bold Rounded | 10pt |
| Medium | 320pt | 100pt | 18pt Semibold | 24pt Bold Rounded | 12pt |
| Large | 380pt | 120pt | 20pt Semibold | 28pt Bold Rounded | 14pt |

### 6.5 Timer Bar Specification

```swift
// Timer bar is a thin rectangle at the bottom of the HUD content area
struct TimerBar {
    static let height: CGFloat = 2
    static let color = DesignSystem.Colors.brandPrimary.opacity(0.6)
    static let cornerRadius: CGFloat = 1  // Slightly rounded ends
    static let bottomOffset: CGFloat = 4  // From bottom of content area

    // Animation: width decreases from 100% to 0% over the auto-dismiss duration
    // Linear animation (not eased) for predictable countdown feel
}
```

### 6.6 Dismiss Button Specification

```swift
struct DismissButton {
    static let iconName = "xmark"
    static let iconSize: CGFloat = 10     // SF Symbol point size
    static let hitTargetSize: CGFloat = 24 // Clickable area
    static let topOffset: CGFloat = 8      // From top of content area
    static let trailingOffset: CGFloat = 8 // From trailing edge
    static let hoverBackgroundRadius: CGFloat = 12
    static let hoverBackgroundOpacity: Double = 0.1
}
```

---

## 7. Button Styles

### 7.1 Primary Button (Onboarding CTAs)

```swift
struct KeyboardyPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(.white)
            .padding(.horizontal, 20)
            .frame(height: 32)
            .frame(minWidth: 100)
            .background(DesignSystem.Colors.brandPrimary)
            .cornerRadius(8)
            .opacity(configuration.isPressed ? 0.85 : 1.0)
    }
}

// Preferred: Use system button style for macOS native feel
// Button("Get Started") { }
//     .buttonStyle(.borderedProminent)
//     .controlSize(.large)
```

Note: For most buttons in Settings, prefer `.buttonStyle(.borderedProminent)` or `.buttonStyle(.bordered)` which give native macOS appearance. The custom style above is for the onboarding window where a more branded look is desired.

### 7.2 Secondary Button

```swift
// Use system bordered style:
Button("I've Already Granted Access") { }
    .buttonStyle(.bordered)
    .controlSize(.regular)
```

### 7.3 Destructive Button

```swift
// Reset All Data button:
Button("Reset All Data...", role: .destructive) { }
    .buttonStyle(.bordered)

// In alerts:
// NSAlert handles destructive button styling automatically
```

### 7.4 Text Button (Links)

```swift
Button("Upgrade to Pro") { }
    .buttonStyle(.plain)
    .foregroundStyle(DesignSystem.Colors.brandPrimary)
    .font(.system(size: 12))
```

### 7.5 HUD Dismiss Button

```swift
struct HUDDismissButton: View {
    @State private var isHovering = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 24, height: 24)
                .background(
                    Circle()
                        .fill(Color.primary.opacity(isHovering ? 0.1 : 0))
                )
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .accessibilityLabel("Dismiss shortcut suggestion")
    }
}
```

---

## 8. Settings Form Styles

### 8.1 macOS Settings Window Pattern

Keyboardy uses the SwiftUI `Settings` scene, which produces a native macOS Settings window:

```swift
@main
struct KeyboardyApp: App {
    var body: some Scene {
        // Menu bar agent (no main window)
        MenuBarExtra("Keyboardy", systemImage: "keyboard") {
            MenuBarDropdownView()
        }

        Settings {
            TabView {
                GeneralSettingsTab()
                    .tabItem {
                        Label("General", systemImage: "gearshape")
                    }

                ThresholdsSettingsTab()
                    .tabItem {
                        Label("Thresholds", systemImage: "slider.horizontal.3")
                    }

                AppsSettingsTab()
                    .tabItem {
                        Label("Apps", systemImage: "app.badge")
                    }
            }
            .frame(width: 500)
        }
    }
}
```

### 8.2 Settings Section Style

```swift
// Use macOS Form for settings layout:
Form {
    Section("Startup") {
        Toggle("Launch at Login", isOn: $launchAtLogin)
        Toggle("Show Percentage in Menu Bar", isOn: $showPercentage)
    }

    Section("HUD Appearance") {
        Picker("Position", selection: $hudPosition) {
            Text("Top Right").tag(HUDPosition.topRight)
            Text("Top Left").tag(HUDPosition.topLeft)
            Text("Bottom Right").tag(HUDPosition.bottomRight)
            Text("Bottom Left").tag(HUDPosition.bottomLeft)
            Text("Center").tag(HUDPosition.center)
        }

        Picker("Size", selection: $hudSize) {
            Text("Small").tag(HUDSize.small)
            Text("Medium").tag(HUDSize.medium)
            Text("Large").tag(HUDSize.large)
        }
        .pickerStyle(.segmented)

        HStack {
            Text("Auto-dismiss")
            Slider(value: $autoDismissDuration, in: 2...10, step: 1)
            Text("\(Int(autoDismissDuration)) seconds")
                .monospacedDigit()
                .frame(width: 80, alignment: .trailing)
        }
    }
}
.formStyle(.grouped)  // macOS grouped form style
```

### 8.3 App List Row Style

```swift
struct AppRowView: View {
    let app: TrackedApp
    @Binding var isEnabled: Bool

    var body: some View {
        HStack(spacing: 12) {
            // App icon
            Image(nsImage: app.icon)
                .resizable()
                .frame(width: 24, height: 24)

            // App name
            Text(app.displayName)
                .font(.system(size: 14))
                .lineLimit(1)
                .truncationMode(.tail)

            Spacer()

            // Efficiency score
            Text(app.efficiencyFormatted)
                .font(.system(size: 13, design: .monospaced))
                .foregroundStyle(DesignSystem.Colors.efficiencyColor(for: app.efficiency))

            // Toggle
            Toggle("", isOn: $isEnabled)
                .labelsHidden()
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(app.displayName), efficiency \(app.efficiencyFormatted), tracking \(isEnabled ? "enabled" : "disabled")")
    }
}
```

---

## 9. Animation Timings

### 9.1 Duration Scale

```swift
enum AnimationDuration {
    /// 100ms -- Instant feedback (dismiss button click, hover state change)
    static let instant: Double = 0.1

    /// 200ms -- Quick transitions (HUD appear/dismiss, fade in/out)
    static let fast: Double = 0.2

    /// 300ms -- Standard transitions (onboarding screen slide, settings tab switch)
    static let standard: Double = 0.3

    /// 400ms -- Deliberate animations (onboarding checkmark spring)
    static let emphasis: Double = 0.4

    /// 500ms -- Slow transitions (reserved for onboarding illustrations)
    static let slow: Double = 0.5
}
```

### 9.2 Easing Curves

```swift
enum AnimationCurve {
    /// Default for most UI transitions
    static let standard = Animation.easeInOut(duration: AnimationDuration.standard)

    /// HUD appear/dismiss
    static let hudAppear = Animation.easeInOut(duration: AnimationDuration.fast)
    static let hudDismissAuto = Animation.easeInOut(duration: AnimationDuration.fast)
    static let hudDismissManual = Animation.easeOut(duration: AnimationDuration.instant)

    /// Timer bar countdown (linear for predictable feel)
    static func timerBar(duration: Double) -> Animation {
        Animation.linear(duration: duration)
    }

    /// Onboarding checkmark spring
    static let checkmarkSpring = Animation.spring(
        response: 0.4,
        dampingFraction: 0.6,
        blendDuration: 0
    )

    /// Hover state changes
    static let hover = Animation.easeInOut(duration: AnimationDuration.instant)

    /// Onboarding screen transitions
    static let screenTransition = Animation.easeInOut(duration: AnimationDuration.standard)
}
```

### 9.3 Animation Catalog

| Animation | Duration | Curve | Reduced Motion Alternative |
|-----------|----------|-------|---------------------------|
| HUD appear | 200ms | easeInOut | Instant (no animation) |
| HUD appear slide offset | 200ms, 10pt | easeInOut | No slide (instant appear) |
| HUD dismiss (auto) | 200ms | easeInOut | Instant (no animation) |
| HUD dismiss (manual) | 100ms | easeOut | Instant (no animation) |
| HUD timer bar | Configurable (2-10s) | linear | No animation (instant dismiss at end) |
| HUD hover background | 100ms | easeInOut | Instant (no animation) |
| Onboarding checkmark | 400ms | spring (0.4, 0.6) | Instant appear at full size |
| Onboarding screen slide | 300ms | easeInOut | Instant switch (cross-fade) |
| Settings tab switch | System-managed | System | System-managed |
| Toggle state change | System-managed | System | System-managed |
| Slider thumb move | System-managed | System | System-managed |
| Error text appear | 200ms | easeInOut | Instant appear |
| Menu dropdown | System-managed | System (NSMenu) | System-managed |
| Inline error fade in | 200ms | easeIn | Instant |

### 9.4 Reduced Motion Implementation

```swift
@Environment(\.accessibilityReduceMotion) var reduceMotion

// Or, at the AppKit level:
let shouldReduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion

// Usage pattern:
func animateHUDAppear() {
    if reduceMotion {
        // Instant appear
        panel.alphaValue = 1.0
    } else {
        // Animated appear
        panel.alphaValue = 0.0
        NSAnimationContext.runAnimationGroup { context in
            context.duration = AnimationDuration.fast
            context.timingFunction = CAMediaTimingFunction(name: .easeInOut)
            panel.animator().alphaValue = 1.0
        }
    }
}
```

---

## 10. Shadows and Elevation

### 10.1 Shadow Levels

macOS uses shadows more sparingly than iOS. Keyboardy follows this convention:

```swift
enum ShadowStyle {
    /// HUD panel shadow (system-managed via NSPanel.hasShadow)
    /// Do not add custom shadows to the HUD -- NSPanel provides its own
    static let hudPanel = true  // Just enable panel.hasShadow = true

    /// Onboarding steps card (subtle)
    static let card = (color: Color.black.opacity(0.08), radius: CGFloat(4), x: CGFloat(0), y: CGFloat(2))

    /// Settings window shadow (system-managed)
    /// Do not add custom shadows -- the window chrome provides its own
}
```

### 10.2 Shadow Guidelines

- **Do**: Let NSPanel and NSWindow manage their own shadows (`.hasShadow = true`)
- **Do**: Use subtle shadow on the onboarding steps card for visual grouping
- **Do not**: Add custom shadows to standard macOS controls
- **Do not**: Use shadows for list rows or form elements in Settings
- **Do not**: Override system window shadows
- **Dark mode**: System window shadows adapt automatically. The onboarding card shadow should be reduced or replaced with a subtle border.

---

## 11. Corner Radius

### 11.1 Radius Scale

```swift
enum CornerRadius {
    /// 4pt -- Small elements (badges, progress bars)
    static let xs: CGFloat = 4

    /// 6pt -- Inline elements (code blocks, small chips)
    static let s: CGFloat = 6

    /// 8pt -- Standard macOS controls (buttons, text fields)
    static let m: CGFloat = 8

    /// 10pt -- Small HUD variant
    static let hudSmall: CGFloat = 10

    /// 12pt -- Default HUD, onboarding cards, grouped sections
    static let l: CGFloat = 12

    /// 14pt -- Large HUD variant
    static let hudLarge: CGFloat = 14

    /// Full rounding (circular)
    static let full: CGFloat = 9999
}
```

### 11.2 Corner Radius by Component

| Component | Radius | Notes |
|-----------|--------|-------|
| HUD panel (small) | 10pt | Applied to NSVisualEffectView.layer |
| HUD panel (medium) | 12pt | Default |
| HUD panel (large) | 14pt | Slightly larger for visual balance |
| HUD dismiss hover circle | full | Circular background |
| HUD timer bar | 1pt | Very subtle rounding on ends |
| Onboarding steps card | 12pt | Visual grouping element |
| Primary button | 8pt | macOS standard (via .borderedProminent) |
| Settings sections | System-managed | .formStyle(.grouped) handles this |
| Menu bar dropdown | System-managed | NSMenu handles this |

---

## 12. Design Tokens (Swift Code)

The following file should be added to the Xcode project as the single source of truth for all design values:

```swift
// DesignSystem.swift

import SwiftUI
import AppKit

// MARK: - Design System

enum DesignSystem {

    // MARK: - Colors

    enum Colors {
        // Brand
        static let brandPrimary = Color("BrandPrimary")  // #3B82F6 / #6096FF

        // Semantic
        static let success = Color.green         // System green (adapts to dark mode)
        static let warning = Color.orange        // System orange
        static let error = Color.red             // System red

        // Text
        static let textPrimary = Color(nsColor: .labelColor)
        static let textSecondary = Color(nsColor: .secondaryLabelColor)
        static let textTertiary = Color(nsColor: .tertiaryLabelColor)

        // Backgrounds
        static let windowBackground = Color(nsColor: .windowBackgroundColor)
        static let controlBackground = Color(nsColor: .controlBackgroundColor)

        // Separators
        static let separator = Color(nsColor: .separatorColor)

        // HUD-specific
        static let hudTimerBar = brandPrimary.opacity(0.6)

        /// Returns color for efficiency percentage
        static func efficiencyColor(for percentage: Int) -> Color {
            switch percentage {
            case 80...100: return success
            case 50..<80:  return warning
            case 0..<50:   return error
            default:       return textSecondary
            }
        }
    }

    // MARK: - Typography

    enum Typography {
        // Display
        static let appName = Font.system(size: 28, weight: .bold)
        static let screenTitle = Font.system(size: 22, weight: .bold)

        // HUD
        static func hudActionName(size: HUDSize) -> Font {
            switch size {
            case .small:  return .system(size: 16, weight: .semibold)
            case .medium: return .system(size: 18, weight: .semibold)
            case .large:  return .system(size: 20, weight: .semibold)
            }
        }

        static func hudShortcut(size: HUDSize) -> Font {
            switch size {
            case .small:  return .system(size: 20, weight: .bold, design: .rounded)
            case .medium: return .system(size: 24, weight: .bold, design: .rounded)
            case .large:  return .system(size: 28, weight: .bold, design: .rounded)
            }
        }

        static func hudMouseRate(size: HUDSize) -> Font {
            switch size {
            case .small:  return .system(size: 13)
            case .medium: return .system(size: 14)
            case .large:  return .system(size: 15)
            }
        }

        // Body
        static let body = Font.system(size: 14)
        static let bodyMedium = Font.system(size: 14, weight: .medium)
        static let small = Font.system(size: 13)
        static let caption = Font.system(size: 12)
        static let micro = Font.system(size: 11)

        // Settings
        static let sectionHeader = Font.system(size: 15, weight: .semibold)
        static let controlLabel = Font.system(size: 13)
        static let helpText = Font.system(size: 12)

        // Menu dropdown
        static let efficiencyScore = Font.system(size: 24, weight: .bold)
        static let trendText = Font.system(size: 12)
        static let shortcutMono = Font.system(size: 13, design: .monospaced)

        // Data
        static let monoData = Font.system(.body, design: .monospaced)
    }

    // MARK: - Spacing

    enum Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let hudOffset: CGFloat = 20
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        static let xxxl: CGFloat = 48
    }

    // MARK: - Corner Radius

    enum Radius {
        static let xs: CGFloat = 4
        static let s: CGFloat = 6
        static let m: CGFloat = 8
        static let l: CGFloat = 12
        static let xl: CGFloat = 14
        static let full: CGFloat = 9999

        static func hud(size: HUDSize) -> CGFloat {
            switch size {
            case .small:  return 10
            case .medium: return 12
            case .large:  return 14
            }
        }
    }

    // MARK: - Animation

    enum Animate {
        static let instant: Double = 0.1
        static let fast: Double = 0.2
        static let standard: Double = 0.3
        static let emphasis: Double = 0.4
        static let slow: Double = 0.5

        static var hudAppear: Animation {
            .easeInOut(duration: fast)
        }

        static var hudDismissAuto: Animation {
            .easeInOut(duration: fast)
        }

        static var hudDismissManual: Animation {
            .easeOut(duration: instant)
        }

        static func timerBar(duration: Double) -> Animation {
            .linear(duration: duration)
        }

        static var checkmarkSpring: Animation {
            .spring(response: 0.4, dampingFraction: 0.6)
        }

        static var hover: Animation {
            .easeInOut(duration: instant)
        }
    }

    // MARK: - HUD Dimensions

    enum HUD {
        static func width(for size: HUDSize) -> CGFloat {
            switch size {
            case .small:  return 280
            case .medium: return 320
            case .large:  return 380
            }
        }

        static func height(for size: HUDSize) -> CGFloat {
            switch size {
            case .small:  return 80
            case .medium: return 100
            case .large:  return 120
            }
        }

        static let timerBarHeight: CGFloat = 2
        static let dismissButtonSize: CGFloat = 24
        static let dismissIconSize: CGFloat = 10
        static let screenEdgeOffset: CGFloat = 20
        static let menuBarClearance: CGFloat = 30
    }

    // MARK: - Icon Sizes

    enum IconSize {
        static let small: CGFloat = 12
        static let medium: CGFloat = 16
        static let large: CGFloat = 24
        static let xlarge: CGFloat = 40
        static let xxlarge: CGFloat = 48
        static let hero: CGFloat = 56
        static let appIcon: CGFloat = 64
    }

    // MARK: - Shadows

    enum Shadow {
        static let card = (
            color: Color.black.opacity(0.08),
            radius: CGFloat(4),
            x: CGFloat(0),
            y: CGFloat(2)
        )
    }
}

// MARK: - Supporting Types

enum HUDSize: String, CaseIterable, Identifiable {
    case small
    case medium
    case large

    var id: String { rawValue }
}

enum HUDPosition: String, CaseIterable, Identifiable {
    case topRight
    case topLeft
    case bottomRight
    case bottomLeft
    case center

    var id: String { rawValue }
}
```

---

## 13. Assets Organization

### 13.1 Color Assets

**Location**: `Assets.xcassets/Colors/`

| Asset Name | Light Mode | Dark Mode | Usage |
|------------|------------|-----------|-------|
| `BrandPrimary` | #3B82F6 | #6096FF | Primary accent, shortcut text, CTAs |

All other colors use system semantic colors (`NSColor.labelColor`, etc.) which do not need asset catalog entries.

### 13.2 App Icon

**Location**: `Assets.xcassets/AppIcon.appiconset/`

Provide the app icon at the following sizes (macOS):
- 16x16 (1x, 2x)
- 32x32 (1x, 2x)
- 128x128 (1x, 2x)
- 256x256 (1x, 2x)
- 512x512 (1x, 2x)

The app icon should:
- Feature a keyboard or keyboard key motif
- Use the brand primary blue as the dominant color
- Be simple and recognizable at 16x16
- Follow macOS icon guidelines (rounded rectangle shape is automatic via macOS)

### 13.3 SF Symbols

No custom symbol assets needed. All icons reference system SF Symbols by name at runtime.

---

## 14. Modifier Key Symbol Reference

For rendering keyboard shortcuts throughout the app:

```swift
enum ModifierSymbol {
    static let command = "\u{2318}"   // ⌘
    static let shift = "\u{21E7}"     // ⇧
    static let option = "\u{2325}"    // ⌥
    static let control = "\u{2303}"   // ⌃
    static let capsLock = "\u{21EA}"  // ⇪

    /// Renders a shortcut string in macOS standard order
    /// Input: NSEvent.ModifierFlags + key character
    /// Output: "⌃⌥⇧⌘H" (control, option, shift, command, key)
    static func format(modifiers: NSEvent.ModifierFlags, key: String) -> String {
        var result = ""
        if modifiers.contains(.control) { result += control }
        if modifiers.contains(.option) { result += option }
        if modifiers.contains(.shift) { result += shift }
        if modifiers.contains(.command) { result += command }
        result += key.uppercased()
        return result
    }
}
```

---

## 15. Implementation Checklist

Before considering the design system complete:

- [ ] `BrandPrimary` color defined in Assets.xcassets with Light and Dark appearances
- [ ] `DesignSystem.swift` file created with all tokens
- [ ] All HUD dimensions tested at Small, Medium, and Large sizes
- [ ] NSVisualEffectView material tested in both Light and Dark mode
- [ ] Timer bar animation tested with all duration values (2-10 seconds)
- [ ] Reduced Motion behavior verified for all animations
- [ ] VoiceOver labels verified for HUD, menu bar dropdown, and Settings
- [ ] Keyboard navigation tested in Settings window (Tab, Arrow keys, Space, Enter)
- [ ] Modifier key symbols render correctly (⌘⇧⌥⌃) with SF Pro Rounded Bold
- [ ] Menu bar icon adapts to Light/Dark menu bar via template rendering
- [ ] Settings form layout tested with Dynamic Type at standard and large sizes
- [ ] Efficiency score colors (green/orange/red) have sufficient contrast in both modes
- [ ] HUD positioning tested on multiple displays and with various Dock positions
- [ ] All system controls (Toggle, Slider, Stepper, Picker) use native macOS styles
- [ ] No custom colors or fonts introduced outside the design system

---

**Document History**:
| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0.0 | 2026-02-20 | UX Designer AI | Initial design system |
