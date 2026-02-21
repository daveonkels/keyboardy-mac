# Implementation Guide: Keyboardy

**Version**: 1.0.0
**Last Updated**: 2026-02-20
**Platform**: macOS 14.0 (Sonoma)+
**Language**: Swift 6.0+
**Framework**: SwiftUI (Settings) + AppKit (HUD, Menu Bar)
**Xcode**: 16.0+

---

## 0. Quick Start

```bash
# 1. Create new Xcode project
# Template: macOS → App
# Name: Keyboardy
# Organization ID: com.keyboardy
# Interface: SwiftUI
# Language: Swift
# Storage: SwiftData
# Include Tests: Yes

# 2. Set minimum deployment target
# Project Settings → General → Minimum Deployments: macOS 14.0

# 3. Configure as menu bar agent
# Info.plist: LSUIElement = YES

# 4. No third-party dependencies (zero SPM packages for v1.0)

# 5. Create folder structure (see Section 2)

# 6. Follow implementation phases (Section 3)

# 7. Run tests
xcodebuild test -scheme Keyboardy -destination 'platform=macOS'

# 8. Build for distribution
xcodebuild archive -scheme Keyboardy -archivePath build/Keyboardy.xcarchive
```

**Estimated Timeline**: 8 weeks for MVP
**Estimated LOC**: ~4,000-5,000 lines of Swift
**Files to Create**: ~40 .swift files
**Third-Party Dependencies**: Zero

---

## 1. Project Setup

### 1.1 Create Xcode Project

1. Open Xcode 16+
2. File → New → Project
3. Choose template: **macOS → App**
4. Configuration:
   - **Product Name**: Keyboardy
   - **Team**: Your development team
   - **Organization Identifier**: com.keyboardy
   - **Interface**: SwiftUI
   - **Language**: Swift
   - **Storage**: SwiftData
   - **Include Tests**: Yes

### 1.2 Project Configuration

**General Tab**:
- **Minimum Deployments**: macOS 14.0
- **Supported Destinations**: Mac only

**Build Settings**:
- **Swift Language Version**: Swift 6
- **Strict Concurrency Checking**: Complete
- **Other Swift Flags**: Add `-strict-concurrency=complete`

**Signing & Capabilities**:
- **Team**: Select your development team
- **Signing Certificate**: Developer ID Application (for direct distribution)
- **Hardened Runtime**: Enable
- **App Sandbox**: Disable (required for CGEvent tap and full Accessibility API access)

### 1.3 Info.plist Configuration

```xml
<!-- Menu bar agent (no Dock icon, no main window) -->
<key>LSUIElement</key>
<true/>

<!-- Accessibility usage description -->
<key>NSAccessibilityUsageDescription</key>
<string>Keyboardy needs Accessibility access to read menu bar shortcuts from your apps and track when you use the mouse for actions that have keyboard shortcuts. All data stays on your Mac.</string>
```

### 1.4 Entitlements

**File**: `Keyboardy.entitlements`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>com.apple.security.app-sandbox</key>
    <false/>
</dict>
</plist>
```

### 1.5 Privacy Manifest

**File**: `PrivacyInfo.xcprivacy`

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>NSPrivacyTracking</key>
    <false/>
    <key>NSPrivacyTrackingDomains</key>
    <array/>
    <key>NSPrivacyCollectedDataTypes</key>
    <array/>
    <key>NSPrivacyAccessedAPITypes</key>
    <array>
        <dict>
            <key>NSPrivacyAccessedAPIType</key>
            <string>NSPrivacyAccessedAPICategoryUserDefaults</string>
            <key>NSPrivacyAccessedAPITypeReasons</key>
            <array>
                <string>CA92.1</string>
            </array>
        </dict>
    </array>
</dict>
</plist>
```

### 1.6 No Third-Party Dependencies

Keyboardy v1.0 has zero external dependencies. All functionality uses Apple frameworks:

| Capability | Framework | Notes |
|-----------|-----------|-------|
| UI (Settings) | SwiftUI | Settings scene |
| UI (HUD) | AppKit (NSPanel, NSVisualEffectView) | Glassmorphic overlay |
| UI (Menu Bar) | AppKit (NSStatusItem, NSMenu) | Menu bar agent |
| Data Persistence | SwiftData | Local-only |
| Preferences | UserDefaults / @AppStorage | Simple key-value |
| Shortcut Discovery | ApplicationServices (AXUIElement) | Accessibility API |
| Event Monitoring | CoreGraphics (CGEvent) | Mouse/keyboard tap |
| App Lifecycle | AppKit (NSWorkspace) | Active app detection |
| Launch at Login | ServiceManagement (SMAppService) | macOS 13+ |
| Logging | os.log / Logger | Structured logging |

---

## 2. File Structure

Create this folder hierarchy in your Xcode project:

```
Keyboardy/
├── App/
│   ├── KeyboardyApp.swift              # @main entry point, LSUIElement agent
│   ├── AppDelegate.swift               # NSApplicationDelegate for lifecycle
│   └── AppCoordinator.swift            # Wires up services, starts monitoring
│
├── Services/
│   ├── Protocols/
│   │   ├── AccessibilityServiceProtocol.swift
│   │   ├── EventMonitorServiceProtocol.swift
│   │   ├── BehaviorTrackingServiceProtocol.swift
│   │   ├── ThresholdEngineProtocol.swift
│   │   ├── HUDPresenterProtocol.swift
│   │   └── AppLifecycleServiceProtocol.swift
│   │
│   ├── AccessibilityService.swift      # AXUIElement menu bar scanning
│   ├── EventMonitorService.swift       # CGEvent tap for mouse/keyboard
│   ├── BehaviorTrackingService.swift   # Action ledger, mouse rate calculation
│   ├── ThresholdEngine.swift           # Three-condition gate logic
│   ├── HUDPresenter.swift              # NSPanel lifecycle, positioning, animation
│   ├── AppLifecycleService.swift       # Active app detection
│   └── StatisticsEngine.swift          # Aggregate stats for menu bar
│
├── Features/
│   ├── MenuBar/
│   │   ├── MenuBarController.swift     # NSStatusItem setup and management
│   │   └── MenuBarViewModel.swift      # Stats for dropdown menu
│   │
│   ├── HUD/
│   │   ├── HUDPanel.swift              # NSPanel subclass (non-activating, floating)
│   │   ├── HUDContentView.swift        # SwiftUI view for HUD content
│   │   └── HUDViewModel.swift          # Current shortcut suggestion data
│   │
│   ├── Settings/
│   │   ├── SettingsView.swift          # Root settings with TabView
│   │   ├── GeneralSettingsView.swift   # Launch at login, menu bar, HUD position
│   │   ├── ThresholdSettingsView.swift # Mouse rate, min count, cooldown
│   │   ├── AppsSettingsView.swift      # Per-app toggles, efficiency scores
│   │   └── SettingsViewModel.swift     # Settings state management
│   │
│   └── Onboarding/
│       ├── OnboardingWindow.swift      # NSWindow for first-launch flow
│       ├── OnboardingView.swift        # SwiftUI onboarding content
│       └── OnboardingViewModel.swift   # Permission check state
│
├── Models/
│   ├── TrackedApp.swift                # App entity with bundle ID
│   ├── ShortcutAction.swift            # Menu action with key combo
│   ├── ActionEvent.swift               # Individual mouse/keyboard event
│   └── KeyCombo.swift                  # Value type for modifier + key
│
├── Core/
│   ├── Storage/
│   │   ├── ShortcutStore.swift         # SwiftData container + queries
│   │   └── PreferencesManager.swift    # UserDefaults typed keys
│   │
│   ├── Extensions/
│   │   ├── AXUIElement+Extensions.swift
│   │   ├── CGEvent+Extensions.swift
│   │   ├── NSScreen+Extensions.swift
│   │   └── Bundle+Extensions.swift
│   │
│   └── Utilities/
│       ├── Logger+Keyboardy.swift      # Subsystem-scoped loggers
│       ├── Constants.swift             # App-wide constants
│       └── PermissionChecker.swift     # AXIsProcessTrusted() wrapper
│
├── Resources/
│   ├── Assets.xcassets                 # App icon, menu bar icon
│   ├── Localizable.xcstrings          # English strings
│   ├── PrivacyInfo.xcprivacy
│   └── Info.plist
│
└── Tests/
    ├── UnitTests/
    │   ├── Services/
    │   │   ├── ThresholdEngineTests.swift
    │   │   ├── BehaviorTrackingServiceTests.swift
    │   │   └── StatisticsEngineTests.swift
    │   ├── Models/
    │   │   ├── KeyComboTests.swift
    │   │   ├── TrackedAppTests.swift
    │   │   └── ShortcutActionTests.swift
    │   └── ViewModels/
    │       ├── MenuBarViewModelTests.swift
    │       ├── HUDViewModelTests.swift
    │       └── SettingsViewModelTests.swift
    │
    └── IntegrationTests/
        ├── ShortcutStoreTests.swift
        └── EventPipelineTests.swift
```

**Key Principles**:
- Services contain the bulk of business logic
- Every service has a protocol for testability
- Each UI surface (HUD, MenuBar, Settings, Onboarding) is self-contained
- Models are shared across services and features
- No networking layer exists in v1.0

---

## 3. Implementation Phases

### Phase 1: Core Infrastructure (Week 1-2)

**Goal**: Data models, persistence, preferences, design tokens, and logging.

---

#### Step 1.1: Constants and Logging

**File**: `Core/Utilities/Constants.swift`

```swift
import Foundation

enum AppConstants {
    static let appName = "Keyboardy"
    static let bundleID = "com.keyboardy.app"

    enum Defaults {
        static let mouseRateThreshold: Double = 0.70
        static let minimumActionCount: Int = 5
        static let cooldownSeconds: Int = 1800    // 30 minutes
        static let hudAutoDismissSeconds: Double = 4.0
        static let hudPosition: String = "topRight"
        static let hudSize: String = "medium"
        static let dataRetentionDays: Int = 90
        static let rescanIntervalSeconds: TimeInterval = 3600  // 1 hour
    }

    enum Limits {
        static let maxQueuedHUDs: Int = 3
        static let eventDebounceMs: Int = 100
        static let maxEventsPerPrune: Int = 10_000
        static let freeAppLimit: Int = 3
    }
}
```

**File**: `Core/Utilities/Logger+Keyboardy.swift`

```swift
import os.log

extension Logger {
    private static let subsystem = AppConstants.bundleID

    static let accessibility = Logger(subsystem: subsystem, category: "accessibility")
    static let events = Logger(subsystem: subsystem, category: "events")
    static let behavior = Logger(subsystem: subsystem, category: "behavior")
    static let hud = Logger(subsystem: subsystem, category: "hud")
    static let threshold = Logger(subsystem: subsystem, category: "threshold")
    static let lifecycle = Logger(subsystem: subsystem, category: "lifecycle")
    static let store = Logger(subsystem: subsystem, category: "store")
}
```

---

#### Step 1.2: Preference Keys

**File**: `Core/Storage/PreferencesManager.swift`

```swift
import Foundation

enum PreferenceKey {
    // Thresholds
    static let mouseRateThreshold = "mouseRateThreshold"
    static let minimumActionCount = "minimumActionCount"
    static let cooldownSeconds = "cooldownSeconds"

    // HUD
    static let hudPosition = "hudPosition"
    static let hudSize = "hudSize"
    static let hudAutoDismissSeconds = "hudAutoDismissSeconds"
    static let hudEnabled = "hudEnabled"

    // General
    static let launchAtLogin = "launchAtLogin"
    static let showMenuBarIcon = "showMenuBarIcon"
    static let hasCompletedOnboarding = "hasCompletedOnboarding"

    // Data
    static let dataRetentionDays = "dataRetentionDays"
}

enum HUDPosition: String, CaseIterable, Codable, Sendable {
    case topRight, topLeft, bottomRight, bottomLeft, center

    var displayName: String {
        switch self {
        case .topRight:     return "Top Right"
        case .topLeft:      return "Top Left"
        case .bottomRight:  return "Bottom Right"
        case .bottomLeft:   return "Bottom Left"
        case .center:       return "Center"
        }
    }
}

enum HUDSize: String, CaseIterable, Codable, Sendable {
    case small, medium, large

    var width: CGFloat {
        switch self {
        case .small:  return 280
        case .medium: return 320
        case .large:  return 380
        }
    }

    var height: CGFloat {
        switch self {
        case .small:  return 80
        case .medium: return 100
        case .large:  return 120
        }
    }
}

/// Registers default values for all preferences on first launch.
/// Call this in AppDelegate.applicationDidFinishLaunching.
func registerDefaultPreferences() {
    let defaults: [String: Any] = [
        PreferenceKey.mouseRateThreshold: AppConstants.Defaults.mouseRateThreshold,
        PreferenceKey.minimumActionCount: AppConstants.Defaults.minimumActionCount,
        PreferenceKey.cooldownSeconds: AppConstants.Defaults.cooldownSeconds,
        PreferenceKey.hudPosition: AppConstants.Defaults.hudPosition,
        PreferenceKey.hudSize: AppConstants.Defaults.hudSize,
        PreferenceKey.hudAutoDismissSeconds: AppConstants.Defaults.hudAutoDismissSeconds,
        PreferenceKey.hudEnabled: true,
        PreferenceKey.launchAtLogin: false,
        PreferenceKey.showMenuBarIcon: true,
        PreferenceKey.hasCompletedOnboarding: false,
        PreferenceKey.dataRetentionDays: AppConstants.Defaults.dataRetentionDays,
    ]
    UserDefaults.standard.register(defaults: defaults)
}
```

---

#### Step 1.3: Data Models

**File**: `Models/KeyCombo.swift`

```swift
import Foundation
import Carbon.HIToolbox

/// Pure value type representing a keyboard shortcut combination.
/// Not persisted in SwiftData directly — composed from ShortcutAction's stored properties.
struct KeyCombo: Equatable, Hashable, Codable, Sendable {
    let key: String
    let modifiers: Modifiers

    struct Modifiers: OptionSet, Hashable, Codable, Sendable {
        let rawValue: Int

        static let command  = Modifiers(rawValue: 1 << 0)
        static let shift    = Modifiers(rawValue: 1 << 1)
        static let option   = Modifiers(rawValue: 1 << 2)
        static let control  = Modifiers(rawValue: 1 << 3)
    }

    /// Human-readable shortcut string using macOS modifier symbols.
    /// Modifier order follows Apple HIG: ⌃ ⌥ ⇧ ⌘ then key.
    var displayString: String {
        var parts: [String] = []
        if modifiers.contains(.control) { parts.append("⌃") }
        if modifiers.contains(.option)  { parts.append("⌥") }
        if modifiers.contains(.shift)   { parts.append("⇧") }
        if modifiers.contains(.command) { parts.append("⌘") }
        parts.append(key.uppercased())
        return parts.joined()
    }

    /// Creates Modifiers from AXMenuItemCmdModifiers bitmask.
    /// AX flags: kAXMenuItemCmdModifierShift = (1 << 0),
    /// kAXMenuItemCmdModifierOption = (1 << 1),
    /// kAXMenuItemCmdModifierControl = (1 << 2),
    /// kAXMenuItemCmdModifierNoCommand = (1 << 3)
    static func modifiersFromAX(_ axModifiers: Int) -> Modifiers {
        var result: Modifiers = [.command]
        if axModifiers & (1 << 3) != 0 { result.remove(.command) }
        if axModifiers & (1 << 0) != 0 { result.insert(.shift) }
        if axModifiers & (1 << 1) != 0 { result.insert(.option) }
        if axModifiers & (1 << 2) != 0 { result.insert(.control) }
        return result
    }
}
```

**File**: `Models/TrackedApp.swift`

```swift
import Foundation
import SwiftData

@Model
final class TrackedApp {
    @Attribute(.unique)
    var bundleIdentifier: String
    var displayName: String
    var lastScanDate: Date?
    var isEnabled: Bool
    var iconData: Data?

    @Relationship(deleteRule: .cascade, inverse: \ShortcutAction.app)
    var shortcuts: [ShortcutAction]

    @Relationship(deleteRule: .cascade, inverse: \ActionEvent.app)
    var events: [ActionEvent]

    var createdAt: Date
    var updatedAt: Date

    @Transient
    var needsRescan: Bool {
        guard let lastScan = lastScanDate else { return true }
        return Date().timeIntervalSince(lastScan) > AppConstants.Defaults.rescanIntervalSeconds
    }

    init(bundleIdentifier: String, displayName: String) {
        self.bundleIdentifier = bundleIdentifier
        self.displayName = displayName
        self.isEnabled = true
        self.shortcuts = []
        self.events = []
        self.createdAt = Date()
        self.updatedAt = Date()
    }
}
```

**File**: `Models/ShortcutAction.swift`

```swift
import Foundation
import SwiftData

@Model
final class ShortcutAction {
    var actionName: String
    var menuPath: String
    var shortcutKeyChar: String
    var shortcutModifiers: Int
    var app: TrackedApp?

    @Relationship(deleteRule: .cascade, inverse: \ActionEvent.action)
    var events: [ActionEvent]

    // Denormalized counts for performance — avoids expensive aggregate queries
    var totalMouseCount: Int
    var totalKeyboardCount: Int
    var lastHUDShownDate: Date?

    var createdAt: Date
    var updatedAt: Date

    @Transient
    var totalCount: Int { totalMouseCount + totalKeyboardCount }

    @Transient
    var mouseRate: Double {
        guard totalCount > 0 else { return 0.0 }
        return Double(totalMouseCount) / Double(totalCount)
    }

    @Transient
    var keyCombo: KeyCombo {
        KeyCombo(key: shortcutKeyChar, modifiers: KeyCombo.Modifiers(rawValue: shortcutModifiers))
    }

    @Transient
    var displayShortcut: String { keyCombo.displayString }

    init(
        actionName: String,
        menuPath: String,
        shortcutKeyChar: String,
        shortcutModifiers: Int,
        app: TrackedApp? = nil
    ) {
        self.actionName = actionName
        self.menuPath = menuPath
        self.shortcutKeyChar = shortcutKeyChar
        self.shortcutModifiers = shortcutModifiers
        self.app = app
        self.events = []
        self.totalMouseCount = 0
        self.totalKeyboardCount = 0
        self.createdAt = Date()
        self.updatedAt = Date()
    }
}
```

**File**: `Models/ActionEvent.swift`

```swift
import Foundation
import SwiftData

@Model
final class ActionEvent {
    var timestamp: Date
    var eventTypeRaw: String

    var action: ShortcutAction?
    var app: TrackedApp?

    @Transient
    var eventType: EventType {
        EventType(rawValue: eventTypeRaw) ?? .mouse
    }

    enum EventType: String, Codable, Sendable {
        case mouse
        case keyboard
    }

    init(eventType: EventType, action: ShortcutAction?, app: TrackedApp?) {
        self.timestamp = Date()
        self.eventTypeRaw = eventType.rawValue
        self.action = action
        self.app = app
    }
}
```

---

#### Step 1.4: SwiftData Store

**File**: `Core/Storage/ShortcutStore.swift`

```swift
import Foundation
import SwiftData
import os.log

@MainActor
final class ShortcutStore {
    let container: ModelContainer
    let context: ModelContext

    init(inMemory: Bool = false) throws {
        let schema = Schema([TrackedApp.self, ShortcutAction.self, ActionEvent.self])
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory
        )
        container = try ModelContainer(for: schema, configurations: config)
        context = ModelContext(container)
        context.autosaveEnabled = true
    }

    // MARK: - TrackedApp Operations

    func fetchOrCreateApp(bundleID: String, displayName: String) throws -> TrackedApp {
        let descriptor = FetchDescriptor<TrackedApp>(
            predicate: #Predicate { $0.bundleIdentifier == bundleID }
        )
        if let existing = try context.fetch(descriptor).first {
            return existing
        }
        let app = TrackedApp(bundleIdentifier: bundleID, displayName: displayName)
        context.insert(app)
        Logger.store.info("Created TrackedApp: \(displayName) (\(bundleID))")
        return app
    }

    func fetchAllApps() throws -> [TrackedApp] {
        let descriptor = FetchDescriptor<TrackedApp>(
            sortBy: [SortDescriptor(\.displayName)]
        )
        return try context.fetch(descriptor)
    }

    func fetchEnabledApps() throws -> [TrackedApp] {
        let descriptor = FetchDescriptor<TrackedApp>(
            predicate: #Predicate { $0.isEnabled },
            sortBy: [SortDescriptor(\.displayName)]
        )
        return try context.fetch(descriptor)
    }

    // MARK: - ShortcutAction Operations

    func upsertShortcuts(_ discovered: [DiscoveredShortcut], for app: TrackedApp) throws {
        for shortcut in discovered {
            let name = shortcut.actionName
            let existing = app.shortcuts.first { $0.actionName == name }
            if let existing {
                existing.shortcutKeyChar = shortcut.keyChar
                existing.shortcutModifiers = shortcut.modifiers
                existing.menuPath = shortcut.menuPath
                existing.updatedAt = Date()
            } else {
                let action = ShortcutAction(
                    actionName: shortcut.actionName,
                    menuPath: shortcut.menuPath,
                    shortcutKeyChar: shortcut.keyChar,
                    shortcutModifiers: shortcut.modifiers,
                    app: app
                )
                context.insert(action)
            }
        }
        app.lastScanDate = Date()
        app.updatedAt = Date()
        Logger.store.info("Upserted \(discovered.count) shortcuts for \(app.displayName)")
    }

    func findAction(name: String, appBundleID: String) throws -> ShortcutAction? {
        let descriptor = FetchDescriptor<ShortcutAction>(
            predicate: #Predicate { action in
                action.actionName == name && action.app?.bundleIdentifier == appBundleID
            }
        )
        return try context.fetch(descriptor).first
    }

    func findActionByShortcut(keyCombo: KeyCombo, appBundleID: String) throws -> ShortcutAction? {
        let key = keyCombo.key
        let mods = keyCombo.modifiers.rawValue
        let descriptor = FetchDescriptor<ShortcutAction>(
            predicate: #Predicate { action in
                action.shortcutKeyChar == key
                && action.shortcutModifiers == mods
                && action.app?.bundleIdentifier == appBundleID
            }
        )
        return try context.fetch(descriptor).first
    }

    // MARK: - ActionEvent Operations

    func recordEvent(type: ActionEvent.EventType, action: ShortcutAction, app: TrackedApp) {
        let event = ActionEvent(eventType: type, action: action, app: app)
        context.insert(event)

        switch type {
        case .mouse:
            action.totalMouseCount += 1
        case .keyboard:
            action.totalKeyboardCount += 1
        }
        action.updatedAt = Date()
    }

    // MARK: - Statistics Queries

    func topMouseRateActions(limit: Int, appBundleID: String? = nil) throws -> [ShortcutAction] {
        var descriptor: FetchDescriptor<ShortcutAction>
        if let bundleID = appBundleID {
            descriptor = FetchDescriptor<ShortcutAction>(
                predicate: #Predicate { $0.app?.bundleIdentifier == bundleID },
                sortBy: [SortDescriptor(\.totalMouseCount, order: .reverse)]
            )
        } else {
            descriptor = FetchDescriptor<ShortcutAction>(
                sortBy: [SortDescriptor(\.totalMouseCount, order: .reverse)]
            )
        }
        descriptor.fetchLimit = limit * 3  // Over-fetch, then filter by mouse rate

        let actions = try context.fetch(descriptor)
        return Array(
            actions
                .filter { $0.totalCount >= 3 && $0.mouseRate > 0.5 }
                .sorted { $0.mouseRate > $1.mouseRate }
                .prefix(limit)
        )
    }

    func todayEfficiency() throws -> Double {
        let calendar = Calendar.current
        let startOfDay = calendar.startOfDay(for: Date())
        let descriptor = FetchDescriptor<ActionEvent>(
            predicate: #Predicate { $0.timestamp >= startOfDay }
        )
        let events = try context.fetch(descriptor)
        guard !events.isEmpty else { return -1 }  // -1 = no data

        let keyboardCount = events.filter { $0.eventTypeRaw == "keyboard" }.count
        return Double(keyboardCount) / Double(events.count)
    }

    // MARK: - Maintenance

    func pruneEvents(olderThan days: Int) throws {
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date())!
        let descriptor = FetchDescriptor<ActionEvent>(
            predicate: #Predicate { $0.timestamp < cutoff }
        )
        let old = try context.fetch(descriptor)
        Logger.store.info("Pruning \(old.count) events older than \(days) days")
        for event in old {
            context.delete(event)
        }
    }

    func resetDataForApp(_ app: TrackedApp) {
        for shortcut in app.shortcuts {
            shortcut.totalMouseCount = 0
            shortcut.totalKeyboardCount = 0
            shortcut.lastHUDShownDate = nil
        }
        for event in app.events {
            context.delete(event)
        }
        app.updatedAt = Date()
    }

    func resetAllData() throws {
        let apps = try fetchAllApps()
        for app in apps {
            context.delete(app)
        }
    }
}
```

---

#### Step 1.5: Design System Tokens

**File**: `Core/DesignSystem/DesignSystem.swift`

```swift
import SwiftUI

enum DesignSystem {
    // MARK: - Colors

    enum Colors {
        // Brand
        static let brandPrimary = Color(light: "#3B82F6", dark: "#6096FF")
        static let brandSecondary = Color(light: "#10B981", dark: "#34D399")

        // Semantic (use system colors for automatic dark mode)
        static let success = Color.green
        static let warning = Color.orange
        static let error = Color.red

        // HUD-specific
        static let hudBackground = Color.clear  // NSVisualEffectView handles blur
        static let hudText = Color.primary
        static let hudSecondary = Color.secondary
    }

    // MARK: - Typography

    enum Typography {
        static let hudActionName = Font.system(.body, design: .default, weight: .semibold)
        static let hudShortcutKeys = Font.system(.title2, design: .rounded, weight: .bold)
        static let hudMouseRate = Font.system(.caption, design: .monospaced)
        static let menuBarTitle = Font.system(.body, design: .monospaced, weight: .medium)
        static let settingsHeading = Font.headline
        static let settingsBody = Font.body
    }

    // MARK: - Spacing

    enum Spacing {
        static let xxs: CGFloat = 2
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    // MARK: - Corner Radius

    enum Radius {
        static let small: CGFloat = 4
        static let medium: CGFloat = 8
        static let large: CGFloat = 12
        static let hud: CGFloat = 16
    }

    // MARK: - Animation

    enum Animation {
        static let instant: Double = 0.1
        static let fast: Double = 0.2
        static let standard: Double = 0.3
        static let emphasis: Double = 0.4
    }

    // MARK: - HUD Dimensions

    enum HUD {
        static func size(for hudSize: HUDSize) -> CGSize {
            CGSize(width: hudSize.width, height: hudSize.height)
        }
        static let padding: CGFloat = 20  // Distance from screen edge
    }
}

// MARK: - Color hex initializer

extension Color {
    init(light: String, dark: String) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                ? NSColor(hex: dark) : NSColor(hex: light)
        })
    }
}

extension NSColor {
    convenience init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let r = Double((int >> 16) & 0xFF) / 255.0
        let g = Double((int >> 8) & 0xFF) / 255.0
        let b = Double(int & 0xFF) / 255.0
        self.init(srgbRed: r, green: g, blue: b, alpha: 1.0)
    }
}
```

---

#### Step 1.6: Permission Checker

**File**: `Core/Utilities/PermissionChecker.swift`

```swift
import ApplicationServices
import os.log

enum PermissionChecker {
    /// Returns true if Accessibility API access is granted.
    static func isAccessibilityGranted() -> Bool {
        AXIsProcessTrusted()
    }

    /// Prompts the user to grant Accessibility access (opens System Settings).
    static func requestAccessibilityAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
        Logger.accessibility.info("Requested Accessibility access")
    }

    /// Polls for Accessibility permission status at interval.
    /// Calls completion on main actor when granted.
    static func pollForAccess(interval: TimeInterval = 1.0, onGranted: @escaping @MainActor () -> Void) {
        Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { timer in
            if AXIsProcessTrusted() {
                timer.invalidate()
                Task { @MainActor in
                    onGranted()
                }
            }
        }
    }
}
```

---

### Phase 2: System Services (Week 2-4)

**Goal**: AccessibilityService, EventMonitorService, AppLifecycleService.

---

#### Step 2.1: Service Protocols

**File**: `Services/Protocols/AccessibilityServiceProtocol.swift`

```swift
import Foundation

protocol AccessibilityServiceProtocol: Sendable {
    func scanMenuBar(for bundleIdentifier: String) async throws -> [DiscoveredShortcut]
    func isAccessibilityGranted() -> Bool
    func requestAccessibilityAccess()
    func menuItemAtMouseLocation() -> MenuItemInfo?
}

struct DiscoveredShortcut: Sendable {
    let actionName: String
    let menuPath: String
    let keyChar: String
    let modifiers: Int
}

struct MenuItemInfo: Sendable {
    let actionName: String
    let menuPath: String
    let keyChar: String?
    let modifiers: Int?
    let appBundleID: String
}
```

**File**: `Services/Protocols/EventMonitorServiceProtocol.swift`

```swift
import Foundation

protocol EventMonitorServiceProtocol: Sendable {
    func startMonitoring(handler: @escaping @Sendable (MonitoredEvent) -> Void) throws
    func stopMonitoring()
    var isMonitoring: Bool { get }
}

enum MonitoredEvent: Sendable {
    case menuClick(MenuItemInfo)
    case keyboardShortcut(KeyCombo, appBundleID: String)
}
```

**File**: `Services/Protocols/BehaviorTrackingServiceProtocol.swift`

```swift
import Foundation

protocol BehaviorTrackingServiceProtocol: Sendable {
    func recordMouseEvent(action: MenuItemInfo) async
    func recordKeyboardEvent(keyCombo: KeyCombo, appBundleID: String) async
    func mouseRate(for actionName: String, appBundleID: String) async -> Double
    func eventCount(for actionName: String, appBundleID: String) async -> Int
    func topMouseRateActions(limit: Int, appBundleID: String?) async -> [ShortcutAction]
    func todayEfficiency() async -> Double
    func pruneOldEvents() async
}
```

**File**: `Services/Protocols/ThresholdEngineProtocol.swift`

```swift
import Foundation

protocol ThresholdEngineProtocol: Sendable {
    func evaluate(action: ShortcutAction) -> ThresholdResult
}

enum ThresholdResult: Sendable {
    case trigger(reason: String)
    case suppress(reason: ThresholdSuppressReason)
}

enum ThresholdSuppressReason: Sendable {
    case mouseRateBelowThreshold(current: Double, threshold: Double)
    case insufficientData(current: Int, minimum: Int)
    case cooldownActive(remainingSeconds: TimeInterval)
    case appDisabled
    case hudDisabled
}
```

**File**: `Services/Protocols/HUDPresenterProtocol.swift`

```swift
import Foundation

protocol HUDPresenterProtocol: Sendable {
    @MainActor func showHUD(for action: ShortcutAction) async
    @MainActor func dismissHUD()
    @MainActor var isHUDVisible: Bool { get }
}
```

**File**: `Services/Protocols/AppLifecycleServiceProtocol.swift`

```swift
import Foundation

protocol AppLifecycleServiceProtocol: Sendable {
    func startObserving(handler: @escaping @Sendable (AppActivationEvent) -> Void)
    func stopObserving()
    var activeAppBundleID: String? { get }
}

struct AppActivationEvent: Sendable {
    let bundleIdentifier: String
    let appName: String
    let isNew: Bool
}
```

---

#### Step 2.2: AccessibilityService

**File**: `Services/AccessibilityService.swift`

```swift
import Foundation
import ApplicationServices
import AppKit
import os.log

actor AccessibilityService: AccessibilityServiceProtocol {

    func isAccessibilityGranted() -> Bool {
        AXIsProcessTrusted()
    }

    func requestAccessibilityAccess() {
        PermissionChecker.requestAccessibilityAccess()
    }

    func scanMenuBar(for bundleIdentifier: String) async throws -> [DiscoveredShortcut] {
        guard isAccessibilityGranted() else {
            throw AccessibilityError.notTrusted
        }

        guard let app = NSRunningApplication.runningApplications(
            withBundleIdentifier: bundleIdentifier
        ).first else {
            throw AccessibilityError.appNotRunning(bundleIdentifier)
        }

        let axApp = AXUIElementCreateApplication(app.processIdentifier)

        var menuBarRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(
            axApp, kAXMenuBarAttribute as CFString, &menuBarRef
        )
        guard result == .success, let menuBar = menuBarRef else {
            throw AccessibilityError.noMenuBar(bundleIdentifier)
        }

        var shortcuts: [DiscoveredShortcut] = []
        traverseMenuItems(
            element: menuBar as! AXUIElement,
            path: [],
            into: &shortcuts
        )

        Logger.accessibility.info(
            "Scanned \(bundleIdentifier): found \(shortcuts.count) shortcuts"
        )
        return shortcuts
    }

    /// Recursively traverses menu hierarchy to find items with keyboard shortcuts.
    private func traverseMenuItems(
        element: AXUIElement,
        path: [String],
        into shortcuts: inout [DiscoveredShortcut]
    ) {
        var childrenRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(
            element, kAXChildrenAttribute as CFString, &childrenRef
        ) == .success,
              let children = childrenRef as? [AXUIElement] else {
            return
        }

        for child in children {
            var titleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(child, kAXTitleAttribute as CFString, &titleRef)
            let title = titleRef as? String ?? ""

            // Skip empty titles (separators)
            guard !title.isEmpty else { continue }

            let currentPath = path + [title]

            // Check for keyboard shortcut
            var cmdCharRef: CFTypeRef?
            var cmdModifiersRef: CFTypeRef?
            let hasChar = AXUIElementCopyAttributeValue(
                child, kAXMenuItemCmdCharAttribute as CFString, &cmdCharRef
            ) == .success
            AXUIElementCopyAttributeValue(
                child, kAXMenuItemCmdModifiersAttribute as CFString, &cmdModifiersRef
            )

            if hasChar, let keyChar = cmdCharRef as? String, !keyChar.isEmpty {
                let modifiers = (cmdModifiersRef as? Int) ?? 0
                shortcuts.append(DiscoveredShortcut(
                    actionName: title,
                    menuPath: currentPath.joined(separator: " > "),
                    keyChar: keyChar,
                    modifiers: modifiers
                ))
            }

            // Recurse into submenus
            traverseMenuItems(element: child, path: currentPath, into: &shortcuts)
        }
    }

    func menuItemAtMouseLocation() -> MenuItemInfo? {
        let mouseLocation = NSEvent.mouseLocation
        let systemWide = AXUIElementCreateSystemWide()

        var elementRef: AXUIElement?
        let result = AXUIElementCopyElementAtPosition(
            systemWide,
            Float(mouseLocation.x),
            Float(mouseLocation.y),
            &elementRef
        )
        guard result == .success, let element = elementRef else { return nil }

        // Check if element is a menu item
        var roleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef)
        guard let role = roleRef as? String, role == "AXMenuItem" else { return nil }

        // Get title
        var titleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXTitleAttribute as CFString, &titleRef)
        let title = titleRef as? String ?? ""
        guard !title.isEmpty else { return nil }

        // Get shortcut info
        var cmdCharRef: CFTypeRef?
        var cmdModifiersRef: CFTypeRef?
        AXUIElementCopyAttributeValue(
            element, kAXMenuItemCmdCharAttribute as CFString, &cmdCharRef
        )
        AXUIElementCopyAttributeValue(
            element, kAXMenuItemCmdModifiersAttribute as CFString, &cmdModifiersRef
        )

        // Get parent app bundle ID
        let appBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""

        return MenuItemInfo(
            actionName: title,
            menuPath: title,  // Full path requires walking up the hierarchy
            keyChar: cmdCharRef as? String,
            modifiers: cmdModifiersRef as? Int,
            appBundleID: appBundleID
        )
    }
}

enum AccessibilityError: Error, LocalizedError {
    case notTrusted
    case appNotRunning(String)
    case noMenuBar(String)
    case scanFailed(String)

    var errorDescription: String? {
        switch self {
        case .notTrusted:
            return "Accessibility access not granted."
        case .appNotRunning(let bundleID):
            return "Application not running: \(bundleID)"
        case .noMenuBar(let bundleID):
            return "No menu bar found for: \(bundleID)"
        case .scanFailed(let reason):
            return "Menu bar scan failed: \(reason)"
        }
    }
}
```

---

#### Step 2.3: EventMonitorService

**File**: `Services/EventMonitorService.swift`

The CGEvent tap is the most performance-critical component. It runs on a dedicated thread and must be fast (< 1ms in the callback).

```swift
import Foundation
import CoreGraphics
import os.log

actor EventMonitorService: EventMonitorServiceProtocol {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var monitorThread: Thread?
    private var handler: (@Sendable (MonitoredEvent) -> Void)?
    private(set) var isMonitoring = false

    /// Listen for left mouse down (menu clicks) and key down (shortcuts)
    private let eventMask: CGEventMask = (
        (1 << CGEventType.leftMouseDown.rawValue) |
        (1 << CGEventType.keyDown.rawValue)
    )

    func startMonitoring(
        handler: @escaping @Sendable (MonitoredEvent) -> Void
    ) throws {
        self.handler = handler

        // Store handler in a context accessible from the C callback
        let context = EventTapContext(handler: handler)
        let contextPtr = Unmanaged.passRetained(context).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: eventMask,
            callback: eventTapCallback,
            userInfo: contextPtr
        ) else {
            Unmanaged<EventTapContext>.fromOpaque(contextPtr).release()
            throw EventMonitorError.tapCreationFailed
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)

        let thread = Thread { [runLoopSource] in
            guard let source = runLoopSource else { return }
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            CFRunLoopRun()
        }
        thread.name = "com.keyboardy.eventmonitor"
        thread.qualityOfService = .userInteractive
        thread.start()
        monitorThread = thread

        isMonitoring = true
        Logger.events.info("CGEvent tap started")
    }

    func stopMonitoring() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            CFRunLoopSourceInvalidate(source)
        }
        eventTap = nil
        runLoopSource = nil
        monitorThread = nil
        isMonitoring = false
        Logger.events.info("CGEvent tap stopped")
    }
}

/// Context object passed to the C callback via userInfo pointer.
final class EventTapContext: @unchecked Sendable {
    // @unchecked is justified: handler is set once during init and never mutated.
    let handler: @Sendable (MonitoredEvent) -> Void

    init(handler: @escaping @Sendable (MonitoredEvent) -> Void) {
        self.handler = handler
    }
}

/// C-function callback. Must be fast — dispatch heavy work asynchronously.
private func eventTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    // Re-enable tap if system disabled it due to timeout
    if type == .tapDisabledByTimeout {
        if let userInfo = userInfo {
            // Re-enable via the tap (need to get the tap reference)
            // This is handled by the monitoring health check
        }
        return Unmanaged.passRetained(event)
    }

    guard let userInfo = userInfo else {
        return Unmanaged.passRetained(event)
    }

    let context = Unmanaged<EventTapContext>.fromOpaque(userInfo).takeUnretainedValue()

    switch type {
    case .leftMouseDown:
        // Dispatch menu item identification asynchronously
        // The AccessibilityService will check what was clicked
        Task { @Sendable in
            // Get the frontmost app's bundle ID synchronously (fast)
            let appBundleID = await MainActor.run {
                NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
            }

            // Check if a menu item was clicked (requires AX API call)
            // This is dispatched off the callback thread
            // The BehaviorTrackingService handles correlation
        }

    case .keyDown:
        // Extract key code and modifier flags
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)
        let flags = event.flags

        // Build KeyCombo from event data
        var modifiers: KeyCombo.Modifiers = []
        if flags.contains(.maskCommand)  { modifiers.insert(.command) }
        if flags.contains(.maskShift)    { modifiers.insert(.shift) }
        if flags.contains(.maskAlternate) { modifiers.insert(.option) }
        if flags.contains(.maskControl)  { modifiers.insert(.control) }

        // Only process if at least Command or Control is held (shortcut-like)
        guard modifiers.contains(.command) || modifiers.contains(.control) else {
            break
        }

        // Convert key code to character
        if let char = keyCharFromKeyCode(Int(keyCode)) {
            let combo = KeyCombo(key: char, modifiers: modifiers)
            Task { @Sendable in
                let appBundleID = await MainActor.run {
                    NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? ""
                }
                context.handler(.keyboardShortcut(combo, appBundleID: appBundleID))
            }
        }

    default:
        break
    }

    return Unmanaged.passRetained(event)
}

/// Converts a macOS virtual key code to a character string.
private func keyCharFromKeyCode(_ keyCode: Int) -> String? {
    // Common key codes to characters mapping
    let keyMap: [Int: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X",
        8: "C", 9: "V", 11: "B", 12: "Q", 13: "W", 14: "E", 15: "R",
        16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6",
        23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8", 29: "0",
        30: "]", 31: "O", 32: "U", 33: "[", 34: "I", 35: "P",
        37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\",
        43: ",", 44: "/", 45: "N", 46: "M", 47: ".",
    ]
    return keyMap[keyCode]
}

enum EventMonitorError: Error, LocalizedError {
    case tapCreationFailed
    case accessibilityNotGranted

    var errorDescription: String? {
        switch self {
        case .tapCreationFailed:
            return "Failed to create CGEvent tap. Ensure Accessibility permission is granted."
        case .accessibilityNotGranted:
            return "Accessibility permission required for event monitoring."
        }
    }
}
```

---

#### Step 2.4: AppLifecycleService

**File**: `Services/AppLifecycleService.swift`

```swift
import AppKit
import os.log

final class AppLifecycleService: AppLifecycleServiceProtocol, @unchecked Sendable {
    // @unchecked: observer token and handler are set once in startObserving, read-only after.
    private var observer: NSObjectProtocol?
    private var knownBundleIDs: Set<String> = []
    private let lock = NSLock()

    var activeAppBundleID: String? {
        NSWorkspace.shared.frontmostApplication?.bundleIdentifier
    }

    func startObserving(handler: @escaping @Sendable (AppActivationEvent) -> Void) {
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            guard let app = notification.userInfo?[NSWorkspace.applicationUserInfoKey]
                    as? NSRunningApplication,
                  let bundleID = app.bundleIdentifier else { return }

            let appName = app.localizedName ?? bundleID

            let isNew: Bool
            self?.lock.lock()
            isNew = !(self?.knownBundleIDs.contains(bundleID) ?? true)
            self?.knownBundleIDs.insert(bundleID)
            self?.lock.unlock()

            let event = AppActivationEvent(
                bundleIdentifier: bundleID,
                appName: appName,
                isNew: isNew
            )
            handler(event)
            Logger.lifecycle.debug("App activated: \(appName) (\(bundleID)), isNew: \(isNew)")
        }
        Logger.lifecycle.info("App lifecycle observation started")
    }

    func stopObserving() {
        if let observer {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        observer = nil
        Logger.lifecycle.info("App lifecycle observation stopped")
    }
}
```

---

### Phase 3: Business Logic (Week 4-5)

**Goal**: ThresholdEngine, BehaviorTrackingService, StatisticsEngine.

---

#### Step 3.1: ThresholdEngine

**File**: `Services/ThresholdEngine.swift`

Pure, stateless evaluator. Takes action data + preferences, returns a decision.

```swift
import Foundation
import os.log

struct ThresholdEngine: ThresholdEngineProtocol {

    func evaluate(action: ShortcutAction) -> ThresholdResult {
        let threshold = UserDefaults.standard.double(forKey: PreferenceKey.mouseRateThreshold)
        let mouseRateThreshold = threshold > 0 ? threshold : AppConstants.Defaults.mouseRateThreshold

        let minCount = UserDefaults.standard.integer(forKey: PreferenceKey.minimumActionCount)
        let minimumCount = minCount > 0 ? minCount : AppConstants.Defaults.minimumActionCount

        let cooldownSec = UserDefaults.standard.integer(forKey: PreferenceKey.cooldownSeconds)
        let cooldown = TimeInterval(cooldownSec > 0 ? cooldownSec : AppConstants.Defaults.cooldownSeconds)

        let hudEnabled = UserDefaults.standard.bool(forKey: PreferenceKey.hudEnabled)

        // Gate 0: HUD globally disabled
        guard hudEnabled else {
            return .suppress(reason: .hudDisabled)
        }

        // Gate 0b: App disabled
        if let app = action.app, !app.isEnabled {
            return .suppress(reason: .appDisabled)
        }

        // Gate 1: Mouse rate must exceed threshold
        guard action.mouseRate > mouseRateThreshold else {
            return .suppress(reason: .mouseRateBelowThreshold(
                current: action.mouseRate,
                threshold: mouseRateThreshold
            ))
        }

        // Gate 2: Sufficient data
        guard action.totalCount >= minimumCount else {
            return .suppress(reason: .insufficientData(
                current: action.totalCount,
                minimum: minimumCount
            ))
        }

        // Gate 3: Cooldown elapsed
        if let lastHUD = action.lastHUDShownDate {
            let elapsed = Date().timeIntervalSince(lastHUD)
            guard elapsed >= cooldown else {
                return .suppress(reason: .cooldownActive(
                    remainingSeconds: cooldown - elapsed
                ))
            }
        }

        let reason = "Mouse rate \(Int(action.mouseRate * 100))% exceeds " +
                     "\(Int(mouseRateThreshold * 100))% after \(action.totalCount) uses"
        Logger.threshold.info("\(reason)")
        return .trigger(reason: reason)
    }
}
```

---

#### Step 3.2: BehaviorTrackingService

**File**: `Services/BehaviorTrackingService.swift`

Maintains the per-app action ledger. Correlates events with tracked actions, updates counts, evaluates thresholds.

```swift
import Foundation
import os.log

actor BehaviorTrackingService: BehaviorTrackingServiceProtocol {
    private let store: ShortcutStore
    private let thresholdEngine: any ThresholdEngineProtocol
    private let hudPresenter: any HUDPresenterProtocol

    init(
        store: ShortcutStore,
        thresholdEngine: any ThresholdEngineProtocol,
        hudPresenter: any HUDPresenterProtocol
    ) {
        self.store = store
        self.thresholdEngine = thresholdEngine
        self.hudPresenter = hudPresenter
    }

    func recordMouseEvent(action menuItemInfo: MenuItemInfo) async {
        await MainActor.run {
            do {
                // Find the matching action in the store
                guard let shortcutAction = try store.findAction(
                    name: menuItemInfo.actionName,
                    appBundleID: menuItemInfo.appBundleID
                ) else {
                    Logger.behavior.debug(
                        "No tracked action for: \(menuItemInfo.actionName) in \(menuItemInfo.appBundleID)"
                    )
                    return
                }

                guard let app = shortcutAction.app else { return }

                // Record the mouse event
                store.recordEvent(type: .mouse, action: shortcutAction, app: app)

                Logger.behavior.debug(
                    "Mouse event: \(menuItemInfo.actionName) — rate: \(Int(shortcutAction.mouseRate * 100))%"
                )

                // Evaluate threshold
                let result = thresholdEngine.evaluate(action: shortcutAction)
                if case .trigger = result {
                    shortcutAction.lastHUDShownDate = Date()
                    Task { @MainActor in
                        await hudPresenter.showHUD(for: shortcutAction)
                    }
                }
            } catch {
                Logger.behavior.error("Failed to record mouse event: \(error)")
            }
        }
    }

    func recordKeyboardEvent(keyCombo: KeyCombo, appBundleID: String) async {
        await MainActor.run {
            do {
                guard let action = try store.findActionByShortcut(
                    keyCombo: keyCombo,
                    appBundleID: appBundleID
                ) else { return }

                guard let app = action.app else { return }

                store.recordEvent(type: .keyboard, action: action, app: app)

                Logger.behavior.debug(
                    "Keyboard event: \(action.actionName) (\(keyCombo.displayString)) — " +
                    "rate: \(Int(action.mouseRate * 100))%"
                )
            } catch {
                Logger.behavior.error("Failed to record keyboard event: \(error)")
            }
        }
    }

    func mouseRate(for actionName: String, appBundleID: String) async -> Double {
        await MainActor.run {
            (try? store.findAction(name: actionName, appBundleID: appBundleID))?.mouseRate ?? 0
        }
    }

    func eventCount(for actionName: String, appBundleID: String) async -> Int {
        await MainActor.run {
            (try? store.findAction(name: actionName, appBundleID: appBundleID))?.totalCount ?? 0
        }
    }

    func topMouseRateActions(limit: Int, appBundleID: String?) async -> [ShortcutAction] {
        await MainActor.run {
            (try? store.topMouseRateActions(limit: limit, appBundleID: appBundleID)) ?? []
        }
    }

    func todayEfficiency() async -> Double {
        await MainActor.run {
            (try? store.todayEfficiency()) ?? -1
        }
    }

    func pruneOldEvents() async {
        let days = UserDefaults.standard.integer(forKey: PreferenceKey.dataRetentionDays)
        let retentionDays = days > 0 ? days : AppConstants.Defaults.dataRetentionDays
        await MainActor.run {
            try? store.pruneEvents(olderThan: retentionDays)
        }
    }
}
```

---

#### Step 3.3: StatisticsEngine

**File**: `Services/StatisticsEngine.swift`

```swift
import Foundation

struct StatisticsEngine {
    private let store: ShortcutStore

    init(store: ShortcutStore) {
        self.store = store
    }

    @MainActor
    func todayEfficiency() -> Double {
        (try? store.todayEfficiency()) ?? -1
    }

    @MainActor
    func topSuggestionsForMenuBar(limit: Int = 3) -> [ShortcutSuggestion] {
        let actions = (try? store.topMouseRateActions(limit: limit)) ?? []
        return actions.map { ShortcutSuggestion(action: $0) }
    }
}

struct ShortcutSuggestion: Identifiable, Sendable {
    let id: String
    let actionName: String
    let shortcutDisplay: String
    let mouseRate: Int
    let appName: String

    init(action: ShortcutAction) {
        self.id = "\(action.app?.bundleIdentifier ?? "")-\(action.actionName)"
        self.actionName = action.actionName
        self.shortcutDisplay = action.displayShortcut
        self.mouseRate = Int(action.mouseRate * 100)
        self.appName = action.app?.displayName ?? "Unknown"
    }
}
```

---

### Phase 4: UI Layer (Week 5-7)

**Goal**: HUD panel, menu bar, settings window, onboarding.

---

#### Step 4.1: HUD Panel

**File**: `Features/HUD/HUDPanel.swift`

```swift
import AppKit
import SwiftUI

final class HUDPanel: NSPanel {
    init<Content: View>(contentView: Content, size: HUDSize = .medium) {
        let frameSize = NSRect(
            x: 0, y: 0,
            width: size.width, height: size.height
        )

        super.init(
            contentRect: frameSize,
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
            backing: .buffered,
            defer: true
        )

        self.level = .floating
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = true
        self.collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary
        ]
        self.isMovableByWindowBackground = false
        self.hidesOnDeactivate = false
        self.ignoresMouseEvents = false

        // Glassmorphic background
        let visualEffect = NSVisualEffectView(
            frame: self.contentRect(forFrameRect: self.frame)
        )
        visualEffect.material = .hudWindow
        visualEffect.state = .active
        visualEffect.blendingMode = .behindWindow
        visualEffect.wantsLayer = true
        visualEffect.layer?.cornerRadius = DesignSystem.Radius.hud
        visualEffect.layer?.masksToBounds = true

        // Host SwiftUI content
        let hostingView = NSHostingView(rootView: contentView)
        hostingView.translatesAutoresizingMaskIntoConstraints = false
        visualEffect.addSubview(hostingView)

        NSLayoutConstraint.activate([
            hostingView.leadingAnchor.constraint(equalTo: visualEffect.leadingAnchor),
            hostingView.trailingAnchor.constraint(equalTo: visualEffect.trailingAnchor),
            hostingView.topAnchor.constraint(equalTo: visualEffect.topAnchor),
            hostingView.bottomAnchor.constraint(equalTo: visualEffect.bottomAnchor),
        ])

        self.contentView = visualEffect
    }

    func positionOnScreen(position: HUDPosition) {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let panelSize = self.frame.size
        let padding = DesignSystem.HUD.padding

        var origin: NSPoint
        switch position {
        case .topRight:
            origin = NSPoint(
                x: screenFrame.maxX - panelSize.width - padding,
                y: screenFrame.maxY - panelSize.height - padding
            )
        case .topLeft:
            origin = NSPoint(
                x: screenFrame.minX + padding,
                y: screenFrame.maxY - panelSize.height - padding
            )
        case .bottomRight:
            origin = NSPoint(
                x: screenFrame.maxX - panelSize.width - padding,
                y: screenFrame.minY + padding
            )
        case .bottomLeft:
            origin = NSPoint(
                x: screenFrame.minX + padding,
                y: screenFrame.minY + padding
            )
        case .center:
            origin = NSPoint(
                x: screenFrame.midX - panelSize.width / 2,
                y: screenFrame.midY - panelSize.height / 2
            )
        }

        self.setFrameOrigin(origin)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
```

**File**: `Features/HUD/HUDContentView.swift`

```swift
import SwiftUI

struct HUDContentView: View {
    let viewModel: HUDViewModel
    var onDismiss: (() -> Void)?

    var body: some View {
        HStack(spacing: DesignSystem.Spacing.m) {
            // Shortcut key display
            Text(viewModel.shortcutDisplay)
                .font(DesignSystem.Typography.hudShortcutKeys)
                .foregroundStyle(.primary)
                .padding(.horizontal, DesignSystem.Spacing.s)
                .padding(.vertical, DesignSystem.Spacing.xs)
                .background(.quaternary)
                .clipShape(RoundedRectangle(cornerRadius: DesignSystem.Radius.medium))

            VStack(alignment: .leading, spacing: DesignSystem.Spacing.xxs) {
                // Action name
                Text(viewModel.actionName)
                    .font(DesignSystem.Typography.hudActionName)
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                // Mouse rate and app name
                Text("\(viewModel.mouseRatePercent)% mouse rate — \(viewModel.appName)")
                    .font(DesignSystem.Typography.hudMouseRate)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            // Dismiss button
            Button {
                onDismiss?()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
        }
        .padding(DesignSystem.Spacing.l)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "Keyboard shortcut suggestion: Use \(viewModel.shortcutDisplay) " +
            "for \(viewModel.actionName)"
        )
    }
}

#Preview {
    HUDContentView(
        viewModel: HUDViewModel(
            actionName: "Find and Replace",
            shortcutDisplay: "⌘⇧H",
            mouseRatePercent: 80,
            appName: "Xcode"
        )
    )
    .frame(width: 320, height: 100)
    .background(.ultraThinMaterial)
}
```

**File**: `Features/HUD/HUDViewModel.swift`

```swift
import Foundation

struct HUDViewModel: Sendable {
    let actionName: String
    let shortcutDisplay: String
    let mouseRatePercent: Int
    let appName: String

    init(action: ShortcutAction) {
        self.actionName = action.actionName
        self.shortcutDisplay = action.displayShortcut
        self.mouseRatePercent = Int(action.mouseRate * 100)
        self.appName = action.app?.displayName ?? "Unknown"
    }

    init(actionName: String, shortcutDisplay: String, mouseRatePercent: Int, appName: String) {
        self.actionName = actionName
        self.shortcutDisplay = shortcutDisplay
        self.mouseRatePercent = mouseRatePercent
        self.appName = appName
    }
}
```

---

#### Step 4.2: HUD Presenter

**File**: `Services/HUDPresenter.swift`

```swift
import AppKit
import SwiftUI
import os.log

@MainActor
final class HUDPresenter: HUDPresenterProtocol {
    private var panel: HUDPanel?
    private var dismissTimer: Timer?
    private var queue: [ShortcutAction] = []
    private(set) var isHUDVisible = false

    func showHUD(for action: ShortcutAction) async {
        // Respect queue limit
        if isHUDVisible {
            guard queue.count < AppConstants.Limits.maxQueuedHUDs else { return }
            queue.append(action)
            return
        }

        let viewModel = HUDViewModel(action: action)
        let contentView = HUDContentView(viewModel: viewModel) { [weak self] in
            self?.dismissHUD()
        }

        let sizeRaw = UserDefaults.standard.string(forKey: PreferenceKey.hudSize) ?? "medium"
        let hudSize = HUDSize(rawValue: sizeRaw) ?? .medium

        let panel = HUDPanel(contentView: contentView, size: hudSize)
        let posRaw = UserDefaults.standard.string(forKey: PreferenceKey.hudPosition) ?? "topRight"
        let position = HUDPosition(rawValue: posRaw) ?? .topRight
        panel.positionOnScreen(position: position)

        self.panel = panel
        self.isHUDVisible = true

        // Fade in
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = DesignSystem.Animation.fast
            panel.animator().alphaValue = 1.0
        }

        // Schedule auto-dismiss
        let duration = UserDefaults.standard.double(forKey: PreferenceKey.hudAutoDismissSeconds)
        let dismissAfter = duration > 0 ? duration : AppConstants.Defaults.hudAutoDismissSeconds
        dismissTimer = Timer.scheduledTimer(
            withTimeInterval: dismissAfter,
            repeats: false
        ) { [weak self] _ in
            Task { @MainActor in
                self?.dismissHUD()
            }
        }

        Logger.hud.info("HUD shown: \(action.actionName) (\(action.displayShortcut))")
    }

    func dismissHUD() {
        guard let panel else { return }

        dismissTimer?.invalidate()
        dismissTimer = nil

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = DesignSystem.Animation.fast
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            panel.orderOut(nil)
            self?.panel = nil
            self?.isHUDVisible = false

            // Show next queued HUD
            if let next = self?.queue.first {
                self?.queue.removeFirst()
                Task { @MainActor in
                    await self?.showHUD(for: next)
                }
            }
        })
    }
}
```

---

#### Step 4.3: Menu Bar Controller

**File**: `Features/MenuBar/MenuBarController.swift`

```swift
import AppKit
import os.log

@MainActor
final class MenuBarController: NSObject {
    private var statusItem: NSStatusItem?
    private let viewModel: MenuBarViewModel

    init(viewModel: MenuBarViewModel) {
        self.viewModel = viewModel
        super.init()
    }

    func setup() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        guard let button = statusItem?.button else { return }

        // Set template image (keyboard SF Symbol)
        if let image = NSImage(systemSymbolName: "keyboard", accessibilityDescription: "Keyboardy") {
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
            button.image = image.withSymbolConfiguration(config)
        }

        updateTitle()
        buildMenu()
    }

    func updateTitle() {
        guard let button = statusItem?.button else { return }
        let efficiency = viewModel.todayEfficiency
        if efficiency >= 0 {
            button.title = " \(Int(efficiency * 100))%"
        } else {
            button.title = " --%"
        }
    }

    private func buildMenu() {
        let menu = NSMenu()

        // Efficiency header
        let efficiencyItem = NSMenuItem(
            title: "Today: --%",
            action: nil,
            keyEquivalent: ""
        )
        efficiencyItem.isEnabled = false
        efficiencyItem.tag = 100
        menu.addItem(efficiencyItem)

        menu.addItem(.separator())

        // Shortcuts to learn header
        let headerItem = NSMenuItem(
            title: "Shortcuts to Learn:",
            action: nil,
            keyEquivalent: ""
        )
        headerItem.isEnabled = false
        menu.addItem(headerItem)

        // Placeholder suggestion items
        for i in 0..<3 {
            let item = NSMenuItem(title: "—", action: nil, keyEquivalent: "")
            item.isEnabled = false
            item.tag = 200 + i
            menu.addItem(item)
        }

        menu.addItem(.separator())

        // Settings
        let settingsItem = NSMenuItem(
            title: "Settings...",
            action: #selector(openSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        // Quit
        menu.addItem(NSMenuItem(
            title: "Quit Keyboardy",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        ))

        statusItem?.menu = menu
        menu.delegate = self
    }

    @objc private func openSettings() {
        NSApp.activate(ignoringOtherApps: true)
        if #available(macOS 14.0, *) {
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        } else {
            NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
        }
    }
}

extension MenuBarController: NSMenuDelegate {
    nonisolated func menuWillOpen(_ menu: NSMenu) {
        Task { @MainActor in
            await viewModel.refreshStats()

            // Update efficiency
            if let item = menu.item(withTag: 100) {
                let eff = viewModel.todayEfficiency
                item.title = eff >= 0
                    ? "Today: \(Int(eff * 100))% keyboard efficiency"
                    : "Today: No data yet"
            }

            // Update suggestions
            let suggestions = viewModel.topSuggestions
            for i in 0..<3 {
                if let item = menu.item(withTag: 200 + i) {
                    if i < suggestions.count {
                        let s = suggestions[i]
                        item.title = "\(s.shortcutDisplay)  \(s.actionName) (\(s.mouseRate)% mouse)"
                    } else {
                        item.title = "—"
                    }
                }
            }

            updateTitle()
        }
    }
}
```

**File**: `Features/MenuBar/MenuBarViewModel.swift`

```swift
import Foundation
import Observation

@Observable
@MainActor
final class MenuBarViewModel {
    var todayEfficiency: Double = -1
    var topSuggestions: [ShortcutSuggestion] = []

    private let statisticsEngine: StatisticsEngine

    init(statisticsEngine: StatisticsEngine) {
        self.statisticsEngine = statisticsEngine
    }

    func refreshStats() async {
        todayEfficiency = statisticsEngine.todayEfficiency()
        topSuggestions = statisticsEngine.topSuggestionsForMenuBar(limit: 3)
    }
}
```

---

#### Step 4.4: Settings Window

**File**: `Features/Settings/SettingsView.swift`

```swift
import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsView()
                .tabItem {
                    Label("General", systemImage: "gear")
                }

            ThresholdSettingsView()
                .tabItem {
                    Label("Thresholds", systemImage: "slider.horizontal.3")
                }

            AppsSettingsView()
                .tabItem {
                    Label("Apps", systemImage: "square.grid.2x2")
                }
        }
        .frame(width: 480, height: 360)
    }
}
```

**File**: `Features/Settings/GeneralSettingsView.swift`

```swift
import SwiftUI
import ServiceManagement

struct GeneralSettingsView: View {
    @AppStorage(PreferenceKey.launchAtLogin) private var launchAtLogin = false
    @AppStorage(PreferenceKey.showMenuBarIcon) private var showMenuBarIcon = true
    @AppStorage(PreferenceKey.hudEnabled) private var hudEnabled = true
    @AppStorage(PreferenceKey.hudPosition) private var hudPosition = "topRight"
    @AppStorage(PreferenceKey.hudSize) private var hudSize = "medium"
    @AppStorage(PreferenceKey.hudAutoDismissSeconds) private var hudAutoDismiss = 4.0

    var body: some View {
        Form {
            Section("Startup") {
                Toggle("Launch at login", isOn: $launchAtLogin)
                    .onChange(of: launchAtLogin) { _, newValue in
                        do {
                            if newValue {
                                try SMAppService.mainApp.register()
                            } else {
                                try SMAppService.mainApp.unregister()
                            }
                        } catch {
                            launchAtLogin = !newValue  // Revert on failure
                        }
                    }
            }

            Section("HUD") {
                Toggle("Show HUD notifications", isOn: $hudEnabled)

                Picker("Position", selection: $hudPosition) {
                    ForEach(HUDPosition.allCases, id: \.rawValue) { pos in
                        Text(pos.displayName).tag(pos.rawValue)
                    }
                }

                Picker("Size", selection: $hudSize) {
                    ForEach(HUDSize.allCases, id: \.rawValue) { size in
                        Text(size.rawValue.capitalized).tag(size.rawValue)
                    }
                }

                HStack {
                    Text("Auto-dismiss after")
                    Slider(value: $hudAutoDismiss, in: 2...10, step: 1) {
                        Text("Duration")
                    }
                    Text("\(Int(hudAutoDismiss))s")
                        .monospacedDigit()
                        .frame(width: 30)
                }
            }

            Section("Data") {
                Button("Reset All Data...", role: .destructive) {
                    // Show confirmation dialog
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}
```

**File**: `Features/Settings/ThresholdSettingsView.swift`

```swift
import SwiftUI

struct ThresholdSettingsView: View {
    @AppStorage(PreferenceKey.mouseRateThreshold) private var mouseRateThreshold = 0.70
    @AppStorage(PreferenceKey.minimumActionCount) private var minimumActionCount = 5
    @AppStorage(PreferenceKey.cooldownSeconds) private var cooldownSeconds = 1800

    private var cooldownMinutes: Binding<Double> {
        Binding(
            get: { Double(cooldownSeconds) / 60.0 },
            set: { cooldownSeconds = Int($0 * 60) }
        )
    }

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading) {
                    HStack {
                        Text("Mouse rate threshold")
                        Spacer()
                        Text("\(Int(mouseRateThreshold * 100))%")
                            .monospacedDigit()
                    }
                    Slider(value: $mouseRateThreshold, in: 0.50...0.90, step: 0.05)
                    Text("HUD appears when mouse usage exceeds this percentage for an action.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Section {
                Stepper(
                    "Minimum action count: \(minimumActionCount)",
                    value: $minimumActionCount,
                    in: 3...20
                )
                Text("HUD won't appear until an action has been performed this many times.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section {
                VStack(alignment: .leading) {
                    HStack {
                        Text("Cooldown period")
                        Spacer()
                        Text("\(Int(cooldownMinutes.wrappedValue)) min")
                            .monospacedDigit()
                    }
                    Slider(value: cooldownMinutes, in: 10...240, step: 10)
                    Text("Minimum time between HUD reminders for the same action.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }
}
```

**File**: `Features/Settings/AppsSettingsView.swift`

```swift
import SwiftUI
import SwiftData

struct AppsSettingsView: View {
    @Query(sort: \TrackedApp.displayName) private var apps: [TrackedApp]

    var body: some View {
        if apps.isEmpty {
            ContentUnavailableView(
                "No Apps Tracked Yet",
                systemImage: "square.grid.2x2.fill",
                description: Text("Start using apps and Keyboardy will begin tracking shortcuts.")
            )
        } else {
            List(apps) { app in
                HStack {
                    // App icon
                    if let iconData = app.iconData,
                       let nsImage = NSImage(data: iconData) {
                        Image(nsImage: nsImage)
                            .resizable()
                            .frame(width: 32, height: 32)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    } else {
                        Image(systemName: "app.fill")
                            .font(.title2)
                            .frame(width: 32, height: 32)
                    }

                    VStack(alignment: .leading) {
                        Text(app.displayName)
                            .font(.headline)
                        Text("\(app.shortcuts.count) shortcuts tracked")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    // Efficiency for this app
                    if app.shortcuts.contains(where: { $0.totalCount > 0 }) {
                        let totalMouse = app.shortcuts.reduce(0) { $0 + $1.totalMouseCount }
                        let totalKb = app.shortcuts.reduce(0) { $0 + $1.totalKeyboardCount }
                        let total = totalMouse + totalKb
                        let efficiency = total > 0
                            ? Int(Double(totalKb) / Double(total) * 100) : 0
                        Text("\(efficiency)%")
                            .font(.system(.body, design: .monospaced))
                            .foregroundStyle(efficiency > 50 ? .green : .orange)
                    }

                    Toggle("", isOn: Binding(
                        get: { app.isEnabled },
                        set: { app.isEnabled = $0 }
                    ))
                    .labelsHidden()
                }
                .padding(.vertical, 2)
            }
        }
    }
}
```

---

#### Step 4.5: Onboarding Window

**File**: `Features/Onboarding/OnboardingView.swift`

```swift
import SwiftUI

struct OnboardingView: View {
    @StateObject private var viewModel = OnboardingViewModel()
    var onComplete: () -> Void

    var body: some View {
        VStack(spacing: DesignSystem.Spacing.xl) {
            switch viewModel.step {
            case .welcome:
                welcomeStep

            case .permission:
                permissionStep

            case .granted:
                grantedStep
            }
        }
        .frame(width: 460, height: 340)
        .padding(DesignSystem.Spacing.xxl)
    }

    private var welcomeStep: some View {
        VStack(spacing: DesignSystem.Spacing.l) {
            Image(systemName: "keyboard")
                .font(.system(size: 48))
                .foregroundStyle(DesignSystem.Colors.brandPrimary)

            Text("Welcome to Keyboardy")
                .font(.title)
                .fontWeight(.bold)

            Text("Keyboardy watches how you work and teaches you the keyboard shortcuts you actually need. No generic lists — just personalized, data-driven nudges.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Spacer()

            Button("Get Started") {
                viewModel.step = .permission
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }

    private var permissionStep: some View {
        VStack(spacing: DesignSystem.Spacing.l) {
            Image(systemName: "lock.shield")
                .font(.system(size: 48))
                .foregroundStyle(.orange)

            Text("Accessibility Permission")
                .font(.title2)
                .fontWeight(.bold)

            Text("Keyboardy needs Accessibility access to read menu bar shortcuts and detect when you use the mouse. All data stays on your Mac — no data is ever sent anywhere.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Spacer()

            Button("Open System Settings") {
                viewModel.requestPermission()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }

    private var grantedStep: some View {
        VStack(spacing: DesignSystem.Spacing.l) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 48))
                .foregroundStyle(.green)

            Text("You're All Set!")
                .font(.title2)
                .fontWeight(.bold)

            Text("Keyboardy is now watching for shortcuts. Use your apps normally — when you keep reaching for the mouse for something with a shortcut, Keyboardy will let you know.")
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)

            Spacer()

            Button("Start Using Keyboardy") {
                UserDefaults.standard.set(true, forKey: PreferenceKey.hasCompletedOnboarding)
                onComplete()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }
}
```

**File**: `Features/Onboarding/OnboardingViewModel.swift`

```swift
import Foundation
import SwiftUI

final class OnboardingViewModel: ObservableObject {
    enum Step {
        case welcome, permission, granted
    }

    @Published var step: Step = .welcome

    func requestPermission() {
        PermissionChecker.requestAccessibilityAccess()

        // Poll until granted
        PermissionChecker.pollForAccess { [weak self] in
            self?.step = .granted
        }
    }
}
```

**File**: `Features/Onboarding/OnboardingWindow.swift`

```swift
import AppKit
import SwiftUI

@MainActor
final class OnboardingWindowController {
    private var window: NSWindow?

    func showIfNeeded(onComplete: @escaping () -> Void) {
        guard !UserDefaults.standard.bool(forKey: PreferenceKey.hasCompletedOnboarding) else {
            onComplete()
            return
        }

        let onboardingView = OnboardingView {
            self.window?.close()
            self.window = nil
            onComplete()
        }

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 420),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.center()
        window.title = "Welcome to Keyboardy"
        window.contentView = NSHostingView(rootView: onboardingView)
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)

        self.window = window
    }
}
```

---

### Phase 5: Integration & App Entry Point (Week 7-8)

**Goal**: Wire up the full pipeline, app entry point, coordinator.

---

#### Step 5.1: AppCoordinator

**File**: `App/AppCoordinator.swift`

```swift
import Foundation
import AppKit
import os.log

@MainActor
final class AppCoordinator {
    // Services
    private let accessibilityService: any AccessibilityServiceProtocol
    private let eventMonitorService: any EventMonitorServiceProtocol
    private let behaviorTrackingService: BehaviorTrackingService
    private let thresholdEngine: any ThresholdEngineProtocol
    private let hudPresenter: HUDPresenter
    private let appLifecycleService: any AppLifecycleServiceProtocol
    private let statisticsEngine: StatisticsEngine

    // UI Controllers
    private let menuBarController: MenuBarController
    private let onboardingController: OnboardingWindowController

    // Storage
    private let store: ShortcutStore

    init() {
        // Initialize storage
        do {
            store = try ShortcutStore()
        } catch {
            fatalError("Failed to create ShortcutStore: \(error)")
        }

        // Initialize services in dependency order
        accessibilityService = AccessibilityService()
        appLifecycleService = AppLifecycleService()
        thresholdEngine = ThresholdEngine()
        hudPresenter = HUDPresenter()
        eventMonitorService = EventMonitorService()

        behaviorTrackingService = BehaviorTrackingService(
            store: store,
            thresholdEngine: thresholdEngine,
            hudPresenter: hudPresenter
        )

        statisticsEngine = StatisticsEngine(store: store)

        let menuBarVM = MenuBarViewModel(statisticsEngine: statisticsEngine)
        menuBarController = MenuBarController(viewModel: menuBarVM)

        onboardingController = OnboardingWindowController()
    }

    func start() {
        Logger.lifecycle.info("AppCoordinator starting")

        // Set up menu bar
        menuBarController.setup()

        // Prune old events
        Task {
            await behaviorTrackingService.pruneOldEvents()
        }

        // Show onboarding or start monitoring
        onboardingController.showIfNeeded { [weak self] in
            self?.startMonitoring()
        }

        // If already granted, start immediately
        if PermissionChecker.isAccessibilityGranted() &&
           UserDefaults.standard.bool(forKey: PreferenceKey.hasCompletedOnboarding) {
            startMonitoring()
        }
    }

    func stop() {
        Logger.lifecycle.info("AppCoordinator stopping")
        eventMonitorService.stopMonitoring()
        appLifecycleService.stopObserving()
    }

    private func startMonitoring() {
        // Start app lifecycle observation
        appLifecycleService.startObserving { [weak self] event in
            Task { @MainActor [weak self] in
                await self?.handleAppActivation(event)
            }
        }

        // Start CGEvent tap
        do {
            try eventMonitorService.startMonitoring { [weak self] event in
                Task { @MainActor [weak self] in
                    await self?.handleMonitoredEvent(event)
                }
            }
        } catch {
            Logger.lifecycle.error("Failed to start event monitoring: \(error)")
        }

        Logger.lifecycle.info("Monitoring pipeline started")
    }

    private func handleAppActivation(_ event: AppActivationEvent) async {
        // Scan menu bar if needed
        guard event.isNew || (try? store.fetchOrCreateApp(
            bundleID: event.bundleIdentifier,
            displayName: event.appName
        ))?.needsRescan == true else { return }

        do {
            let shortcuts = try await accessibilityService.scanMenuBar(
                for: event.bundleIdentifier
            )
            let app = try store.fetchOrCreateApp(
                bundleID: event.bundleIdentifier,
                displayName: event.appName
            )

            // Cache app icon
            if app.iconData == nil,
               let nsApp = NSRunningApplication.runningApplications(
                   withBundleIdentifier: event.bundleIdentifier
               ).first,
               let icon = nsApp.icon {
                app.iconData = icon.tiffRepresentation
            }

            try store.upsertShortcuts(shortcuts, for: app)
        } catch {
            Logger.lifecycle.error(
                "Failed to scan \(event.appName): \(error)"
            )
        }
    }

    private func handleMonitoredEvent(_ event: MonitoredEvent) async {
        switch event {
        case .menuClick(let menuItemInfo):
            // Only process if the item has a shortcut
            guard menuItemInfo.keyChar != nil else { return }
            await behaviorTrackingService.recordMouseEvent(action: menuItemInfo)

        case .keyboardShortcut(let keyCombo, let appBundleID):
            await behaviorTrackingService.recordKeyboardEvent(
                keyCombo: keyCombo,
                appBundleID: appBundleID
            )
        }
    }
}
```

---

#### Step 5.2: App Entry Point

**File**: `App/AppDelegate.swift`

```swift
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var coordinator: AppCoordinator?

    func applicationDidFinishLaunching(_ notification: Notification) {
        registerDefaultPreferences()
        coordinator = AppCoordinator()
        coordinator?.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator?.stop()
    }
}
```

**File**: `App/KeyboardyApp.swift`

```swift
import SwiftUI
import SwiftData

@main
struct KeyboardyApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    let container: ModelContainer

    init() {
        do {
            let schema = Schema([TrackedApp.self, ShortcutAction.self, ActionEvent.self])
            let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            container = try ModelContainer(for: schema, configurations: config)
        } catch {
            fatalError("Failed to create ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        Settings {
            SettingsView()
        }
        .modelContainer(container)
    }
}
```

---

## 4. Testing Implementation

### 4.1 Unit Tests

**File**: `Tests/UnitTests/Services/ThresholdEngineTests.swift`

```swift
import XCTest
@testable import Keyboardy

final class ThresholdEngineTests: XCTestCase {
    var sut: ThresholdEngine!

    override func setUp() {
        super.setUp()
        sut = ThresholdEngine()
        // Set known defaults
        UserDefaults.standard.set(0.70, forKey: PreferenceKey.mouseRateThreshold)
        UserDefaults.standard.set(5, forKey: PreferenceKey.minimumActionCount)
        UserDefaults.standard.set(1800, forKey: PreferenceKey.cooldownSeconds)
        UserDefaults.standard.set(true, forKey: PreferenceKey.hudEnabled)
    }

    func testTrigger_allConditionsMet() {
        let action = makeAction(mouse: 8, keyboard: 2, lastHUD: Date.distantPast)
        guard case .trigger = sut.evaluate(action: action) else {
            XCTFail("Expected trigger")
            return
        }
    }

    func testSuppress_mouseRateBelowThreshold() {
        let action = makeAction(mouse: 3, keyboard: 7, lastHUD: Date.distantPast)
        guard case .suppress(.mouseRateBelowThreshold) = sut.evaluate(action: action) else {
            XCTFail("Expected suppress: mouseRateBelowThreshold")
            return
        }
    }

    func testSuppress_insufficientData() {
        let action = makeAction(mouse: 3, keyboard: 0, lastHUD: Date.distantPast)
        guard case .suppress(.insufficientData) = sut.evaluate(action: action) else {
            XCTFail("Expected suppress: insufficientData")
            return
        }
    }

    func testSuppress_cooldownActive() {
        let action = makeAction(mouse: 8, keyboard: 2, lastHUD: Date())
        guard case .suppress(.cooldownActive) = sut.evaluate(action: action) else {
            XCTFail("Expected suppress: cooldownActive")
            return
        }
    }

    func testSuppress_hudDisabled() {
        UserDefaults.standard.set(false, forKey: PreferenceKey.hudEnabled)
        let action = makeAction(mouse: 8, keyboard: 2, lastHUD: Date.distantPast)
        guard case .suppress(.hudDisabled) = sut.evaluate(action: action) else {
            XCTFail("Expected suppress: hudDisabled")
            return
        }
    }

    func testSuppress_appDisabled() {
        let action = makeAction(mouse: 8, keyboard: 2, lastHUD: Date.distantPast)
        action.app?.isEnabled = false
        guard case .suppress(.appDisabled) = sut.evaluate(action: action) else {
            XCTFail("Expected suppress: appDisabled")
            return
        }
    }

    func testTrigger_exactlyAtThreshold() {
        // 70% mouse rate with exactly 5 actions should trigger
        let action = makeAction(mouse: 4, keyboard: 1, lastHUD: Date.distantPast)
        // mouseRate = 4/5 = 80% > 70%, count = 5 >= 5
        guard case .trigger = sut.evaluate(action: action) else {
            XCTFail("Expected trigger at threshold boundary")
            return
        }
    }

    func testTrigger_firstHUD_noLastDate() {
        let action = makeAction(mouse: 8, keyboard: 2, lastHUD: nil)
        guard case .trigger = sut.evaluate(action: action) else {
            XCTFail("Expected trigger when no previous HUD shown")
            return
        }
    }

    // MARK: - Helpers

    private func makeAction(
        mouse: Int, keyboard: Int, lastHUD: Date?
    ) -> ShortcutAction {
        let app = TrackedApp(bundleIdentifier: "com.test.app", displayName: "Test")
        let action = ShortcutAction(
            actionName: "Test", menuPath: "Edit > Test",
            shortcutKeyChar: "T", shortcutModifiers: 0, app: app
        )
        action.totalMouseCount = mouse
        action.totalKeyboardCount = keyboard
        action.lastHUDShownDate = lastHUD
        return action
    }
}
```

**File**: `Tests/UnitTests/Models/KeyComboTests.swift`

```swift
import XCTest
@testable import Keyboardy

final class KeyComboTests: XCTestCase {
    func testDisplayString_commandOnly() {
        let combo = KeyCombo(key: "C", modifiers: [.command])
        XCTAssertEqual(combo.displayString, "⌘C")
    }

    func testDisplayString_allModifiers() {
        let combo = KeyCombo(key: "H", modifiers: [.control, .option, .shift, .command])
        XCTAssertEqual(combo.displayString, "⌃⌥⇧⌘H")
    }

    func testDisplayString_shiftCommand() {
        let combo = KeyCombo(key: "F", modifiers: [.shift, .command])
        XCTAssertEqual(combo.displayString, "⇧⌘F")
    }

    func testModifiersFromAX_defaultCommand() {
        // AX modifiers = 0 means Command only
        let mods = KeyCombo.modifiersFromAX(0)
        XCTAssertEqual(mods, [.command])
    }

    func testModifiersFromAX_shiftCommand() {
        // AX: shift = (1 << 0) = 1
        let mods = KeyCombo.modifiersFromAX(1)
        XCTAssertEqual(mods, [.command, .shift])
    }

    func testModifiersFromAX_noCommand() {
        // AX: noCommand = (1 << 3) = 8
        let mods = KeyCombo.modifiersFromAX(8)
        XCTAssertEqual(mods, [])
    }

    func testModifiersFromAX_controlOptionShift() {
        // AX: shift(1) + option(2) + control(4) = 7
        let mods = KeyCombo.modifiersFromAX(7)
        XCTAssertEqual(mods, [.command, .shift, .option, .control])
    }
}
```

### 4.2 Integration Tests

**File**: `Tests/IntegrationTests/ShortcutStoreTests.swift`

```swift
import XCTest
@testable import Keyboardy

@MainActor
final class ShortcutStoreTests: XCTestCase {
    var store: ShortcutStore!

    override func setUp() async throws {
        store = try ShortcutStore(inMemory: true)
    }

    func testFetchOrCreateApp_createsNew() throws {
        let app = try store.fetchOrCreateApp(bundleID: "com.test", displayName: "Test")
        XCTAssertEqual(app.bundleIdentifier, "com.test")
        XCTAssertEqual(app.displayName, "Test")
        XCTAssertTrue(app.isEnabled)
    }

    func testFetchOrCreateApp_returnsExisting() throws {
        let first = try store.fetchOrCreateApp(bundleID: "com.test", displayName: "Test")
        let second = try store.fetchOrCreateApp(bundleID: "com.test", displayName: "Test")
        XCTAssertEqual(first.bundleIdentifier, second.bundleIdentifier)
    }

    func testUpsertShortcuts() throws {
        let app = try store.fetchOrCreateApp(bundleID: "com.test", displayName: "Test")
        let discovered = [
            DiscoveredShortcut(actionName: "Copy", menuPath: "Edit > Copy", keyChar: "C", modifiers: 0),
            DiscoveredShortcut(actionName: "Paste", menuPath: "Edit > Paste", keyChar: "V", modifiers: 0),
        ]
        try store.upsertShortcuts(discovered, for: app)
        XCTAssertEqual(app.shortcuts.count, 2)
    }

    func testRecordEvent_updatesCount() throws {
        let app = try store.fetchOrCreateApp(bundleID: "com.test", displayName: "Test")
        let discovered = [DiscoveredShortcut(
            actionName: "Copy", menuPath: "Edit > Copy", keyChar: "C", modifiers: 0
        )]
        try store.upsertShortcuts(discovered, for: app)

        let action = app.shortcuts.first!
        store.recordEvent(type: .mouse, action: action, app: app)
        store.recordEvent(type: .mouse, action: action, app: app)
        store.recordEvent(type: .keyboard, action: action, app: app)

        XCTAssertEqual(action.totalMouseCount, 2)
        XCTAssertEqual(action.totalKeyboardCount, 1)
        XCTAssertEqual(action.mouseRate, 2.0 / 3.0, accuracy: 0.001)
    }

    func testFullEventLifecycle() throws {
        // Create app → discover shortcuts → record events → check threshold
        let app = try store.fetchOrCreateApp(bundleID: "com.test", displayName: "Test")
        let discovered = [DiscoveredShortcut(
            actionName: "Find", menuPath: "Edit > Find", keyChar: "F", modifiers: 0
        )]
        try store.upsertShortcuts(discovered, for: app)

        let action = app.shortcuts.first!

        // Record 8 mouse, 2 keyboard events
        for _ in 0..<8 { store.recordEvent(type: .mouse, action: action, app: app) }
        for _ in 0..<2 { store.recordEvent(type: .keyboard, action: action, app: app) }

        XCTAssertEqual(action.totalCount, 10)
        XCTAssertEqual(action.mouseRate, 0.8, accuracy: 0.001)

        // Threshold should trigger
        let engine = ThresholdEngine()
        UserDefaults.standard.set(0.70, forKey: PreferenceKey.mouseRateThreshold)
        UserDefaults.standard.set(5, forKey: PreferenceKey.minimumActionCount)
        UserDefaults.standard.set(1800, forKey: PreferenceKey.cooldownSeconds)
        UserDefaults.standard.set(true, forKey: PreferenceKey.hudEnabled)

        let result = engine.evaluate(action: action)
        guard case .trigger = result else {
            XCTFail("Expected trigger")
            return
        }
    }

    func testPruneEvents() throws {
        let app = try store.fetchOrCreateApp(bundleID: "com.test", displayName: "Test")
        let discovered = [DiscoveredShortcut(
            actionName: "Copy", menuPath: "Edit > Copy", keyChar: "C", modifiers: 0
        )]
        try store.upsertShortcuts(discovered, for: app)

        let action = app.shortcuts.first!
        store.recordEvent(type: .mouse, action: action, app: app)

        // Pruning with 0 days should remove everything
        try store.pruneEvents(olderThan: 0)
    }
}
```

### 4.3 Mock Implementations

**File**: `Tests/Mocks/MockAccessibilityService.swift`

```swift
@testable import Keyboardy

final class MockAccessibilityService: AccessibilityServiceProtocol {
    var isGranted = true
    var shortcutsToReturn: [DiscoveredShortcut] = []
    var scanCallCount = 0

    func isAccessibilityGranted() -> Bool { isGranted }
    func requestAccessibilityAccess() {}

    func scanMenuBar(for bundleIdentifier: String) async throws -> [DiscoveredShortcut] {
        scanCallCount += 1
        return shortcutsToReturn
    }

    func menuItemAtMouseLocation() -> MenuItemInfo? { nil }
}
```

**File**: `Tests/Mocks/MockHUDPresenter.swift`

```swift
@testable import Keyboardy

@MainActor
final class MockHUDPresenter: HUDPresenterProtocol {
    var showCallCount = 0
    var lastShownAction: ShortcutAction?
    private(set) var isHUDVisible = false

    func showHUD(for action: ShortcutAction) async {
        showCallCount += 1
        lastShownAction = action
        isHUDVisible = true
    }

    func dismissHUD() {
        isHUDVisible = false
    }
}
```

---

## 5. Build & Run Checklist

Before each build:

1. **Verify Info.plist**: `LSUIElement = true`
2. **Verify entitlements**: App Sandbox = false
3. **Verify deployment target**: macOS 14.0
4. **Verify Swift version**: 6.0+ with strict concurrency

### Debug Testing Without Accessibility

For development without granting Accessibility to Xcode debug builds:

1. Add launch argument `--mock-accessibility-trusted` in scheme editor
2. In `PermissionChecker`, check for this argument and return `true`
3. Use `MockAccessibilityService` with hardcoded shortcuts for your test apps

```swift
// In PermissionChecker.swift, add:
static func isAccessibilityGranted() -> Bool {
    #if DEBUG
    if ProcessInfo.processInfo.arguments.contains("--mock-accessibility-trusted") {
        return true
    }
    #endif
    return AXIsProcessTrusted()
}
```

### Testing the Full Pipeline

1. Build and run Keyboardy
2. Grant Accessibility permission in System Settings
3. Switch to any app (e.g., Finder, Safari)
4. Click menu items that have keyboard shortcuts
5. Verify Console.app shows tracking logs (filter by `com.keyboardy`)
6. After threshold conditions are met, verify HUD appears
7. Check menu bar shows efficiency percentage

---

## 6. Release Preparation

### 6.1 Build for Distribution

```bash
# Archive
xcodebuild archive \
  -scheme Keyboardy \
  -archivePath build/Keyboardy.xcarchive \
  -configuration Release

# Export app from archive
xcodebuild -exportArchive \
  -archivePath build/Keyboardy.xcarchive \
  -exportPath build/ \
  -exportOptionsPlist ExportOptions.plist

# Create DMG (requires create-dmg: brew install create-dmg)
create-dmg \
  --volname "Keyboardy" \
  --window-size 500 300 \
  --icon-size 128 \
  --icon "Keyboardy.app" 130 150 \
  --app-drop-link 370 150 \
  "build/Keyboardy.dmg" \
  "build/Keyboardy.app"

# Sign DMG
codesign --sign "Developer ID Application: YOUR_TEAM" build/Keyboardy.dmg

# Notarize
xcrun notarytool submit build/Keyboardy.dmg \
  --apple-id "$APPLE_ID" \
  --team-id "$TEAM_ID" \
  --password "$APP_PASSWORD" \
  --wait

# Staple
xcrun stapler staple build/Keyboardy.dmg
```

### 6.2 Pre-Release Checklist

- [ ] All unit tests pass
- [ ] Integration tests pass with in-memory store
- [ ] Manual testing on macOS 14, 15
- [ ] HUD appears correctly on all screen positions
- [ ] Menu bar shows efficiency percentage
- [ ] Settings changes take effect immediately
- [ ] Launch at Login works
- [ ] Onboarding flow completes successfully
- [ ] Quitting the app stops all monitoring
- [ ] CPU usage < 2% idle, < 5% active (Activity Monitor)
- [ ] Memory < 50MB (Activity Monitor)
- [ ] Binary size < 10MB
- [ ] Notarization succeeds
- [ ] DMG opens and app drags to Applications folder

---

## 7. Troubleshooting

### CGEvent Tap Fails to Create

**Symptom**: `EventMonitorError.tapCreationFailed`
**Cause**: Accessibility permission not granted or revoked.
**Fix**: Check `AXIsProcessTrusted()`. Guide user to System Settings > Privacy & Security > Accessibility.

### Menu Bar Scan Returns Empty

**Symptom**: `AccessibilityError.noMenuBar` or zero shortcuts discovered.
**Cause**: App uses non-standard menu (Electron apps, games) or app not fully launched.
**Fix**: Wait for app activation notification, retry scan. Log and skip unscannable apps.

### HUD Doesn't Appear

**Symptom**: Threshold should trigger but no HUD shows.
**Debug**:
1. Check Console.app logs filtered by `com.keyboardy.threshold`
2. Verify `ThresholdResult` — is it `.suppress`? Which condition failed?
3. Check `PreferenceKey.hudEnabled` is `true`
4. Check the app's `isEnabled` is `true`
5. Check cooldown — was a HUD shown recently for this action?

### High CPU Usage

**Symptom**: > 5% CPU in Activity Monitor.
**Cause**: CGEvent callback doing too much work synchronously.
**Fix**: Ensure all heavy processing (SwiftData writes, AX queries) is dispatched asynchronously from the callback. The callback should only extract event type + coordinates and dispatch.

### SwiftData Crashes

**Symptom**: EXC_BAD_ACCESS in SwiftData operations.
**Cause**: Concurrent access from multiple threads.
**Fix**: Ensure all `ModelContext` operations happen on `@MainActor`. Services dispatch writes via `await MainActor.run { ... }`.

---

**Document History**:

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0.0 | 2026-02-20 | Implementation Guide Generator | Initial implementation guide |
