# Technical Architecture: Keyboardy

**Version**: 1.0.0
**Last Updated**: 2026-02-20
**Status**: Draft
**Owner**: Technical Architect
**Platform**: macOS 14.0 (Sonoma)+

---

## 1. Architecture Overview

### 1.1 Architecture Pattern

**Selected Pattern**: MVVM with @Observable + Service Layer (macOS Agent Architecture)

**Reasoning**:
Keyboardy is a macOS menu bar agent, not a traditional windowed application. It has no main window, no navigation hierarchy, and no content views in the conventional sense. The architecture must support:
- A headless background agent that monitors system events continuously
- An NSStatusItem menu bar interface (not SwiftUI navigation)
- A floating NSPanel HUD that appears over all other applications
- A SwiftUI Settings window (macOS native `Settings` scene)
- Heavy reliance on macOS system APIs (Accessibility, CGEvent) that are inherently imperative

MVVM with a service layer is the right choice because:
1. **Services encapsulate macOS system API complexity** -- AXUIElement, CGEvent taps, and NSPanel management are imperative APIs that should not leak into views or view models
2. **@Observable view models** bridge the gap between imperative services and declarative SwiftUI settings views
3. **The app has minimal UI surface** -- no navigation stacks, no tab views, no complex view hierarchies to manage
4. **TCA would be over-engineered** for an app with two views (Settings window and HUD overlay) and most complexity in background services

**Characteristics**:
- **Layers**: Presentation (SwiftUI views + NSPanel) -> ViewModel (@Observable) -> Services (business logic) -> Data (SwiftData + UserDefaults)
- **Data Flow**: Unidirectional for UI state; event-driven for background monitoring pipeline
- **State Management**: @Observable for view models, Swift actors for thread-safe service state
- **Testability**: Protocol-based service interfaces enable dependency injection and mocking

### 1.2 High-Level Component Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│                        macOS System Layer                          │
│  ┌─────────────┐  ┌──────────────┐  ┌───────────────────────────┐ │
│  │ Accessibility│  │  CGEvent Tap │  │  NSWorkspace Notifications│ │
│  │  API (AX*)   │  │  (Mouse/KB)  │  │  (App Activation)        │ │
│  └──────┬──────┘  └──────┬───────┘  └────────────┬──────────────┘ │
└─────────┼────────────────┼───────────────────────┼────────────────┘
          │                │                       │
┌─────────┼────────────────┼───────────────────────┼────────────────┐
│         ▼                ▼                       ▼                │
│  ┌──────────────┐ ┌──────────────┐ ┌──────────────────────────┐  │
│  │ Accessibility│ │EventMonitor  │ │  AppLifecycleService     │  │
│  │   Service    │ │  Service     │ │  (active app detection)  │  │
│  └──────┬───────┘ └──────┬───────┘ └────────────┬─────────────┘  │
│         │                │                       │                │
│         ▼                ▼                       ▼                │
│  ┌─────────────────────────────────────────────────────────────┐  │
│  │              BehaviorTrackingService                        │  │
│  │  (correlates mouse clicks with menu actions, maintains      │  │
│  │   per-app action ledger, calculates mouse rates)            │  │
│  └──────────────────────┬──────────────────────────────────────┘  │
│                         │                                         │
│         ┌───────────────┼───────────────┐                        │
│         ▼               ▼               ▼                        │
│  ┌──────────────┐ ┌──────────┐  ┌──────────────┐                │
│  │  Threshold   │ │ Shortcut │  │  Statistics   │                │
│  │   Engine     │ │  Store   │  │   Engine      │                │
│  └──────┬───────┘ │(SwiftDa.)│  └──────┬───────┘                │
│         │         └──────────┘         │                         │
│         │              Service Layer   │                         │
└─────────┼──────────────────────────────┼─────────────────────────┘
          │                              │
┌─────────┼──────────────────────────────┼─────────────────────────┐
│         ▼                              ▼        Presentation     │
│  ┌──────────────┐              ┌──────────────┐                  │
│  │ HUDPresenter │              │  MenuBar      │                 │
│  │ (NSPanel +   │              │  Controller   │                 │
│  │  SwiftUI)    │              │ (NSStatusItem) │                │
│  └──────────────┘              └──────┬───────┘                  │
│                                       │                          │
│                                ┌──────▼───────┐                  │
│                                │   Settings   │                  │
│                                │   Window     │                  │
│                                │  (SwiftUI)   │                  │
│                                └──────────────┘                  │
└──────────────────────────────────────────────────────────────────┘
```

### 1.3 Event Processing Pipeline

The core of Keyboardy is an event-driven pipeline, not a request-response UI app. Here is how a mouse click on a menu item flows through the system:

```
User clicks menu item in any app
           │
           ▼
┌──────────────────────┐
│  CGEvent tap fires   │  (EventMonitorService)
│  mouseDown event     │
└──────────┬───────────┘
           │
           ▼
┌──────────────────────┐
│  Identify click      │  (EventMonitorService)
│  target via AX API   │
│  - Is it a menu item?│
│  - What's the action?│
└──────────┬───────────┘
           │ Yes, menu item
           ▼
┌──────────────────────┐
│  Look up shortcut    │  (AccessibilityService)
│  for this menu item  │
│  via AXMenuItemCmd*  │
└──────────┬───────────┘
           │
           ▼
┌──────────────────────┐
│  Log ActionEvent     │  (BehaviorTrackingService)
│  type: .mouse        │
│  action: "Find..."   │
│  app: "com.apple.Xcode"
└──────────┬───────────┘
           │
           ▼
┌──────────────────────┐
│  Evaluate threshold  │  (ThresholdEngine)
│  - mouse_rate > 70%? │
│  - count > 5?        │
│  - cooldown elapsed? │
└──────────┬───────────┘
           │ All three conditions met
           ▼
┌──────────────────────┐
│  Show HUD            │  (HUDPresenter)
│  "Find and Replace"  │
│  Cmd+Shift+H         │
│  "80% mouse rate"    │
└──────────────────────┘
```

### 1.4 Key Architectural Decisions

| Decision | Choice | Alternative Considered | Rationale |
|----------|--------|----------------------|-----------|
| App Type | Menu bar agent (LSUIElement) | Standard windowed app | No main window needed; runs as background agent with menu bar presence |
| UI Framework | SwiftUI (Settings) + AppKit (HUD/MenuBar) | Pure SwiftUI | NSPanel and NSStatusItem require AppKit; SwiftUI used only for Settings views |
| Data Persistence | SwiftData | Core Data, SQLite | Modern API, integrates with SwiftUI @Query, sufficient for local-only storage |
| Architecture Pattern | MVVM + Service Layer | TCA, Clean Architecture | Balanced complexity; most logic lives in services, minimal view layer |
| Event Monitoring | CGEvent tap | NSEvent global monitor | CGEvent tap is lower-level, more reliable for intercepting before delivery |
| HUD Overlay | NSPanel (non-activating) | SwiftUI overlay window | NSPanel with `.nonactivatingPanel` style prevents stealing focus from user's app |
| Preferences | UserDefaults (via @AppStorage) | SwiftData, plist files | Simple key-value preferences; no relational data needed |
| Concurrency | Swift actors + async/await | Combine, GCD | Modern Swift concurrency; actors provide thread safety for shared service state |
| Distribution | Direct download + notarization | Mac App Store | Full Accessibility API access requires non-sandboxed binary; App Store limits CGEvent tap |
| Networking | None (v1.0) | URLSession skeleton | No backend for v1.0; avoid over-engineering unused infrastructure |

---

## 2. Technology Stack

### 2.1 Apple Frameworks

**UI & Presentation**:
- **SwiftUI** -- Settings window views, HUD content view (hosted inside NSPanel)
  - macOS 14.0+ for @Observable, modern SwiftUI features
  - `Settings` scene for native macOS preferences window
  - @AppStorage for UserDefaults-backed preference bindings
- **AppKit** -- NSPanel, NSStatusItem, NSMenu, NSVisualEffectView
  - NSPanel with `styleMask: [.nonactivatingPanel]` for floating HUD
  - NSStatusItem for menu bar icon and dropdown
  - NSHostingView to embed SwiftUI inside NSPanel
  - NSVisualEffectView for glassmorphic blur

**System Integration**:
- **ApplicationServices / Accessibility** -- AXUIElement, AXObserver
  - `AXUIElement` for reading menu bar structure
  - `AXMenuItemCmdChar` / `AXMenuItemCmdModifiers` for shortcut extraction
  - `AXIsProcessTrusted()` for permission checking
- **CoreGraphics** -- CGEvent tap for global input monitoring
  - `CGEvent.tapCreate()` for mouse click interception
  - `CGEventTapLocation.cgSessionEventTap` for session-level monitoring
- **Cocoa / AppKit** -- NSWorkspace, NSRunningApplication
  - `NSWorkspace.shared.frontmostApplication` for active app detection
  - `NSWorkspace.didActivateApplicationNotification` for app switch events

**Data Persistence**:
- **SwiftData** (macOS 14+) -- Structured data storage
  - @Model macro for TrackedApp, ShortcutAction, ActionEvent
  - ModelContainer configured at app launch
  - @Query in Settings views for displaying tracked apps and stats
- **UserDefaults** -- Simple preferences (via @AppStorage)
  - Threshold values, HUD position, auto-dismiss duration
  - Per-app enable/disable toggles
  - Launch at login preference

**Other Frameworks**:
- **os.log** / **Logger** -- Structured logging for debugging
- **ServiceManagement** -- SMAppService for Launch at Login (macOS 13+)
- **UniformTypeIdentifiers** -- Bundle ID handling

### 2.2 Third-Party Dependencies

**Decision**: Zero third-party dependencies for v1.0.

All required functionality is available through Apple frameworks. Keyboardy is a focused macOS utility with no networking, no complex UI components, and no need for analytics SDKs. Keeping the dependency count at zero means:
- No supply chain attack surface
- No license compliance concerns
- No dependency update churn
- Smaller binary size (target < 10MB)
- Easier notarization

### 2.3 Development Tools

- **Xcode**: 16.0+ (latest stable)
- **macOS Deployment Target**: macOS 14.0 Sonoma
- **Swift Version**: Swift 6.0+ (strict concurrency checking enabled)
- **Package Manager**: Swift Package Manager (SPM) -- reserved for future use
- **CI/CD**: GitHub Actions with macOS runner (notarization + stapling pipeline)
- **Linting**: SwiftLint (development only, not a runtime dependency)
- **Code Signing**: Developer ID Application certificate (for direct distribution)
- **Notarization**: `notarytool` via Xcode or command line

---

## 3. App Structure

### 3.1 Module Breakdown

```
Keyboardy/
├── App/
│   ├── KeyboardyApp.swift              # @main entry point, LSUIElement agent
│   ├── AppDelegate.swift               # NSApplicationDelegate for lifecycle
│   └── AppCoordinator.swift            # Wires up services, starts monitoring
│
├── Services/                           # Core business logic (all protocols + implementations)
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
│   ├── AppLifecycleService.swift       # Active app detection, app switch handling
│   └── StatisticsEngine.swift          # Aggregate stats for menu bar display
│
├── Features/
│   ├── MenuBar/
│   │   ├── MenuBarController.swift     # NSStatusItem setup and management
│   │   └── MenuBarViewModel.swift      # Stats data for dropdown menu
│   │
│   ├── HUD/
│   │   ├── HUDPanel.swift              # NSPanel subclass (non-activating, floating)
│   │   ├── HUDContentView.swift        # SwiftUI view for HUD content
│   │   └── HUDViewModel.swift          # Current shortcut suggestion data
│   │
│   ├── Settings/
│   │   ├── SettingsView.swift          # Root settings view with TabView
│   │   ├── GeneralSettingsView.swift   # Launch at login, menu bar, HUD position
│   │   ├── ThresholdSettingsView.swift # Mouse rate, min count, cooldown sliders
│   │   ├── AppsSettingsView.swift      # Per-app toggles, efficiency scores
│   │   └── SettingsViewModel.swift     # Settings state management
│   │
│   └── Onboarding/
│       ├── OnboardingWindow.swift      # NSWindow for first-launch flow
│       ├── OnboardingView.swift        # SwiftUI onboarding content
│       └── OnboardingViewModel.swift   # Permission check state
│
├── Models/                             # Domain models (SwiftData @Model classes)
│   ├── TrackedApp.swift                # App entity with bundle ID, name, icon
│   ├── ShortcutAction.swift            # Menu action with shortcut key combo
│   ├── ActionEvent.swift               # Individual mouse/keyboard event log
│   └── KeyCombo.swift                  # Value type for modifier + key representation
│
├── Core/
│   ├── Storage/
│   │   ├── ShortcutStore.swift         # SwiftData container wrapper + queries
│   │   └── PreferencesManager.swift    # UserDefaults wrapper with typed keys
│   │
│   ├── Extensions/
│   │   ├── AXUIElement+Extensions.swift # Helpers for Accessibility API
│   │   ├── CGEvent+Extensions.swift     # Helpers for event processing
│   │   ├── NSScreen+Extensions.swift    # Screen geometry helpers
│   │   └── Bundle+Extensions.swift      # App icon and name extraction
│   │
│   └── Utilities/
│       ├── Logger+Keyboardy.swift      # Subsystem-scoped os.log loggers
│       ├── Constants.swift             # App-wide constants (thresholds, timers)
│       └── PermissionChecker.swift     # AXIsProcessTrusted() wrapper
│
├── Resources/
│   ├── Assets.xcassets                 # App icon, menu bar icon, HUD assets
│   ├── Localizable.xcstrings          # English strings (localization-ready)
│   ├── PrivacyInfo.xcprivacy          # Privacy manifest
│   └── Info.plist                      # LSUIElement = true, etc.
│
└── Tests/
    ├── UnitTests/
    │   ├── Services/
    │   │   ├── BehaviorTrackingServiceTests.swift
    │   │   ├── ThresholdEngineTests.swift
    │   │   └── StatisticsEngineTests.swift
    │   ├── Models/
    │   │   ├── TrackedAppTests.swift
    │   │   ├── ShortcutActionTests.swift
    │   │   └── KeyComboTests.swift
    │   └── ViewModels/
    │       ├── MenuBarViewModelTests.swift
    │       ├── HUDViewModelTests.swift
    │       └── SettingsViewModelTests.swift
    │
    └── IntegrationTests/
        ├── ShortcutStoreTests.swift    # SwiftData CRUD integration
        └── EventPipelineTests.swift    # End-to-end event flow
```

**Organizational Principles**:
- **Service-first architecture**: The bulk of logic lives in `Services/`, not in views or view models
- **Protocol-driven services**: Every service has a protocol in `Services/Protocols/` for testability
- **Feature-based UI organization**: Each UI surface (MenuBar, HUD, Settings, Onboarding) is self-contained
- **Models are shared**: SwiftData models used across services and features
- **Core for infrastructure**: Storage wrappers, extensions, and utilities that span the entire app

### 3.2 Data Models

#### TrackedApp

Represents an application whose menu bar shortcuts have been scanned and whose usage is being monitored.

```swift
import Foundation
import SwiftData

@Model
final class TrackedApp {
    // Identity
    @Attribute(.unique)
    var bundleIdentifier: String
    var displayName: String
    var lastScanDate: Date?

    // State
    var isEnabled: Bool
    var iconData: Data?  // NSImage PNG representation, cached

    // Relationships
    @Relationship(deleteRule: .cascade, inverse: \ShortcutAction.app)
    var shortcuts: [ShortcutAction]

    @Relationship(deleteRule: .cascade, inverse: \ActionEvent.app)
    var events: [ActionEvent]

    // Metadata
    var createdAt: Date
    var updatedAt: Date

    // Computed (transient)
    @Transient
    var needsRescan: Bool {
        guard let lastScan = lastScanDate else { return true }
        return Date().timeIntervalSince(lastScan) > 3600  // Re-scan after 1 hour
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

#### ShortcutAction

A specific menu action within an app that has an associated keyboard shortcut.

```swift
import Foundation
import SwiftData

@Model
final class ShortcutAction {
    // Identity — composite of app bundle ID + menu path ensures uniqueness
    var actionName: String          // e.g., "Find and Replace"
    var menuPath: String            // e.g., "Edit > Find > Find and Replace"

    // Shortcut key combination (stored as primitive types for SwiftData)
    var shortcutKeyChar: String     // e.g., "H"
    var shortcutModifiers: Int      // Bitmask: Cmd=1, Shift=2, Option=4, Control=8

    // Relationships
    var app: TrackedApp?

    @Relationship(deleteRule: .cascade, inverse: \ActionEvent.action)
    var events: [ActionEvent]

    // Aggregated stats (denormalized for performance)
    var totalMouseCount: Int
    var totalKeyboardCount: Int
    var lastHUDShownDate: Date?

    // Metadata
    var createdAt: Date
    var updatedAt: Date

    // Computed
    @Transient
    var totalCount: Int {
        totalMouseCount + totalKeyboardCount
    }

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
    var displayShortcut: String {
        keyCombo.displayString
    }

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

#### ActionEvent

An individual usage event -- either a mouse click or keyboard shortcut press for a tracked action.

```swift
import Foundation
import SwiftData

@Model
final class ActionEvent {
    // Event data
    var timestamp: Date
    var eventTypeRaw: String    // "mouse" or "keyboard" (stored as String for SwiftData)

    // Relationships
    var action: ShortcutAction?
    var app: TrackedApp?

    // Computed
    @Transient
    var eventType: EventType {
        EventType(rawValue: eventTypeRaw) ?? .mouse
    }

    enum EventType: String, Codable {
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

#### KeyCombo (Value Type)

A pure value type representing a keyboard shortcut combination. Not persisted in SwiftData directly -- composed from ShortcutAction's stored properties.

```swift
import Foundation
import Carbon.HIToolbox  // For virtual key codes if needed

struct KeyCombo: Equatable, Hashable, Codable, Sendable {
    let key: String                // The character key, e.g., "H", "F", "C"
    let modifiers: Modifiers

    struct Modifiers: OptionSet, Hashable, Codable, Sendable {
        let rawValue: Int

        static let command  = Modifiers(rawValue: 1 << 0)  // Cmd (⌘)
        static let shift    = Modifiers(rawValue: 1 << 1)  // Shift (⇧)
        static let option   = Modifiers(rawValue: 1 << 2)  // Option (⌥)
        static let control  = Modifiers(rawValue: 1 << 3)  // Control (⌃)
    }

    /// Human-readable shortcut string using macOS modifier symbols.
    /// Example: "⌃⌥⇧⌘H"
    /// Modifier order follows Apple HIG: Control, Option, Shift, Command, then key.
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
    /// AX modifier flags: kAXMenuItemCmdModifierShift = (1 << 0),
    /// kAXMenuItemCmdModifierOption = (1 << 1),
    /// kAXMenuItemCmdModifierControl = (1 << 2),
    /// kAXMenuItemCmdModifierNoCommand = (1 << 3)
    static func modifiersFromAX(_ axModifiers: Int) -> Modifiers {
        var result: Modifiers = [.command]  // Command is default unless NoCommand flag
        if axModifiers & (1 << 3) != 0 {   // kAXMenuItemCmdModifierNoCommand
            result.remove(.command)
        }
        if axModifiers & (1 << 0) != 0 { result.insert(.shift) }
        if axModifiers & (1 << 1) != 0 { result.insert(.option) }
        if axModifiers & (1 << 2) != 0 { result.insert(.control) }
        return result
    }
}
```

#### UserPreferences (UserDefaults-backed, not SwiftData)

Preferences are stored in UserDefaults and accessed via @AppStorage in SwiftUI views or a typed wrapper in services.

```swift
import Foundation

enum PreferenceKey {
    // Thresholds
    static let mouseRateThreshold = "mouseRateThreshold"          // Double, default 0.70
    static let minimumActionCount = "minimumActionCount"          // Int, default 5
    static let cooldownSeconds = "cooldownSeconds"                // Int, default 1800 (30 min)

    // HUD
    static let hudPosition = "hudPosition"                        // String, default "topRight"
    static let hudSize = "hudSize"                                // String, default "medium"
    static let hudAutoDismissSeconds = "hudAutoDismissSeconds"    // Double, default 4.0
    static let hudEnabled = "hudEnabled"                          // Bool, default true

    // General
    static let launchAtLogin = "launchAtLogin"                    // Bool, default false
    static let showMenuBarIcon = "showMenuBarIcon"                // Bool, default true
    static let hasCompletedOnboarding = "hasCompletedOnboarding"  // Bool, default false

    // Data
    static let dataRetentionDays = "dataRetentionDays"            // Int, default 90
}

enum HUDPosition: String, CaseIterable, Codable, Sendable {
    case topRight
    case topLeft
    case bottomRight
    case bottomLeft
    case center
}

enum HUDSize: String, CaseIterable, Codable, Sendable {
    case small
    case medium
    case large
}
```

**Entity Relationships**:

```
TrackedApp (1) ──── (many) ShortcutAction
     │                          │
     │                          │
  (many)                     (many)
     │                          │
     ▼                          ▼
 ActionEvent ◄────────── ActionEvent
 (via app)               (via action)
```

- **TrackedApp** has many **ShortcutAction** (one-to-many, cascade delete)
- **TrackedApp** has many **ActionEvent** (one-to-many, cascade delete)
- **ShortcutAction** has many **ActionEvent** (one-to-many, cascade delete)
- **ActionEvent** belongs to both a **ShortcutAction** and a **TrackedApp**

**SwiftData Considerations**:
- `@Attribute(.unique)` on `TrackedApp.bundleIdentifier` prevents duplicate app entries
- Denormalized counts on `ShortcutAction` (`totalMouseCount`, `totalKeyboardCount`) avoid expensive aggregate queries on every threshold evaluation
- `ActionEvent` records are retained for 90 days (configurable), then pruned by a maintenance task
- Deletion cascades from TrackedApp through to ShortcutAction and ActionEvent

### 3.3 App Lifecycle Architecture

Keyboardy runs as an **LSUIElement agent** (no Dock icon, no main window). This is configured in `Info.plist`:

```xml
<key>LSUIElement</key>
<true/>
```

**App Entry Point**:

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
        // Settings window (opened via menu bar "Settings..." item)
        Settings {
            SettingsView()
        }
        .modelContainer(container)

        // No WindowGroup -- this is a menu bar agent, not a windowed app
    }
}
```

**AppDelegate** handles imperative setup that SwiftUI's `App` protocol cannot:

```swift
import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var coordinator: AppCoordinator?

    func applicationDidFinishLaunching(_ notification: Notification) {
        coordinator = AppCoordinator()
        coordinator?.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator?.stop()
    }
}
```

**AppCoordinator** wires together all services and starts the monitoring pipeline:

```swift
@MainActor
final class AppCoordinator {
    // Services
    private let accessibilityService: any AccessibilityServiceProtocol
    private let eventMonitorService: any EventMonitorServiceProtocol
    private let behaviorTrackingService: any BehaviorTrackingServiceProtocol
    private let thresholdEngine: any ThresholdEngineProtocol
    private let hudPresenter: any HUDPresenterProtocol
    private let menuBarController: MenuBarController
    private let appLifecycleService: any AppLifecycleServiceProtocol

    // Storage
    private let shortcutStore: ShortcutStore
    private let modelContainer: ModelContainer

    init() {
        // Initialize in dependency order
        // ... (dependency injection wiring)
    }

    func start() {
        // 1. Check Accessibility permission
        // 2. If not granted, show onboarding
        // 3. If granted, start monitoring pipeline
        // 4. Set up menu bar icon
        // 5. Begin listening for app activation events
    }

    func stop() {
        // Tear down CGEvent tap
        // Flush pending writes to SwiftData
        // Clean up NSPanel
    }
}
```

---

## 4. Service Layer Architecture

### 4.1 Service Protocols

Every service conforms to a protocol for testability. Dependencies are injected via initializers.

#### AccessibilityServiceProtocol

```swift
import Foundation

/// Scans application menu bars via the macOS Accessibility API to discover
/// keyboard shortcuts associated with menu items.
protocol AccessibilityServiceProtocol: Sendable {
    /// Scans the menu bar of the specified application and returns discovered shortcuts.
    /// - Parameter bundleIdentifier: The bundle ID of the app to scan.
    /// - Returns: Array of discovered shortcut actions.
    /// - Throws: AccessibilityError if the app cannot be accessed.
    func scanMenuBar(for bundleIdentifier: String) async throws -> [DiscoveredShortcut]

    /// Checks whether the current process has Accessibility API access.
    func isAccessibilityGranted() -> Bool

    /// Requests Accessibility access (opens System Settings).
    func requestAccessibilityAccess()

    /// Identifies the menu item at the current mouse location, if any.
    /// Used by EventMonitorService to correlate mouse clicks with menu actions.
    func menuItemAtMouseLocation() -> MenuItemInfo?
}

struct DiscoveredShortcut: Sendable {
    let actionName: String
    let menuPath: String
    let keyChar: String
    let modifiers: Int  // AX modifier bitmask
}

struct MenuItemInfo: Sendable {
    let actionName: String
    let menuPath: String
    let keyChar: String?
    let modifiers: Int?
    let appBundleID: String
}
```

#### EventMonitorServiceProtocol

```swift
import Foundation

/// Manages a CGEvent tap to intercept global mouse clicks and keyboard shortcuts.
/// Runs on a dedicated background thread to avoid blocking the main thread.
protocol EventMonitorServiceProtocol: Sendable {
    /// Starts the CGEvent tap for mouse and keyboard monitoring.
    /// - Parameter handler: Callback invoked for each relevant event.
    func startMonitoring(handler: @escaping @Sendable (MonitoredEvent) -> Void) throws

    /// Stops the CGEvent tap and releases resources.
    func stopMonitoring()

    /// Whether the event tap is currently active.
    var isMonitoring: Bool { get }
}

enum MonitoredEvent: Sendable {
    case menuClick(MenuItemInfo)
    case keyboardShortcut(KeyCombo, appBundleID: String)
}
```

#### BehaviorTrackingServiceProtocol

```swift
import Foundation

/// Maintains the per-app action ledger. Correlates mouse clicks and keyboard
/// shortcuts with tracked actions, updates counts, and provides real-time metrics.
protocol BehaviorTrackingServiceProtocol: Sendable {
    /// Records a mouse click event for a menu action.
    func recordMouseEvent(action: MenuItemInfo) async

    /// Records a keyboard shortcut event.
    func recordKeyboardEvent(keyCombo: KeyCombo, appBundleID: String) async

    /// Returns the current mouse rate for a specific action.
    func mouseRate(for actionName: String, appBundleID: String) async -> Double

    /// Returns the total event count for a specific action.
    func eventCount(for actionName: String, appBundleID: String) async -> Int

    /// Returns the top N actions by mouse rate for a given app (or all apps).
    func topMouseRateActions(limit: Int, appBundleID: String?) async -> [ShortcutAction]

    /// Returns today's aggregate keyboard efficiency percentage.
    func todayEfficiency() async -> Double

    /// Prunes events older than the retention period.
    func pruneOldEvents() async
}
```

#### ThresholdEngineProtocol

```swift
import Foundation

/// Evaluates the three-condition gate to determine whether a HUD should be shown
/// for a given action. Conditions: mouse rate > threshold, action count > minimum,
/// cooldown elapsed since last HUD.
protocol ThresholdEngineProtocol: Sendable {
    /// Evaluates whether a HUD should trigger for the given action.
    /// - Parameter action: The ShortcutAction to evaluate.
    /// - Returns: A trigger result indicating whether to show the HUD and why/why not.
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

#### HUDPresenterProtocol

```swift
import Foundation

/// Manages the lifecycle of the glassmorphic HUD overlay panel.
/// Handles creation, positioning, animation, queueing, and dismissal.
protocol HUDPresenterProtocol: Sendable {
    /// Shows a HUD with the given shortcut suggestion.
    /// If a HUD is already visible, queues this one for display after dismissal.
    @MainActor
    func showHUD(for action: ShortcutAction) async

    /// Dismisses the currently visible HUD immediately.
    @MainActor
    func dismissHUD()

    /// Whether a HUD is currently visible.
    @MainActor
    var isHUDVisible: Bool { get }
}
```

#### AppLifecycleServiceProtocol

```swift
import Foundation

/// Monitors which application is currently active (frontmost) and triggers
/// menu bar re-scans when the user switches between apps.
protocol AppLifecycleServiceProtocol: Sendable {
    /// Starts observing app activation events.
    func startObserving(handler: @escaping @Sendable (AppActivationEvent) -> Void)

    /// Stops observing.
    func stopObserving()

    /// Returns the currently frontmost application's bundle identifier.
    var activeAppBundleID: String? { get }
}

struct AppActivationEvent: Sendable {
    let bundleIdentifier: String
    let appName: String
    let isNew: Bool  // True if this app hasn't been scanned yet
}
```

### 4.2 CGEvent Tap Architecture

The CGEvent tap is the most performance-critical and security-sensitive component. It intercepts mouse clicks globally at the session level.

**Design Principles**:
- Runs on a **dedicated background thread** with its own CFRunLoop -- never blocks the main thread
- The event callback must be **fast** (< 1ms) -- any heavy processing is dispatched asynchronously
- The tap is **passive** (listen-only) -- events are never modified or blocked
- If the tap is disabled by the system (timeout), it is automatically re-enabled

```swift
import Foundation
import CoreGraphics

actor EventMonitorService: EventMonitorServiceProtocol {
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var monitorThread: Thread?
    private var handler: (@Sendable (MonitoredEvent) -> Void)?

    private(set) var isMonitoring = false

    /// Event mask: listen for left mouse down (menu clicks)
    /// and key down (keyboard shortcuts).
    private let eventMask: CGEventMask = (
        (1 << CGEventType.leftMouseDown.rawValue) |
        (1 << CGEventType.keyDown.rawValue)
    )

    func startMonitoring(handler: @escaping @Sendable (MonitoredEvent) -> Void) throws {
        self.handler = handler

        // Create the event tap at session level (passive, listen-only)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,         // IMPORTANT: never modify events
            eventsOfInterest: eventMask,
            callback: eventTapCallback,
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            throw EventMonitorError.tapCreationFailed
        }

        eventTap = tap
        runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)

        // Run on dedicated thread to avoid blocking main thread
        monitorThread = Thread {
            CFRunLoopAddSource(CFRunLoopGetCurrent(), self.runLoopSource, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            CFRunLoopRun()
        }
        monitorThread?.name = "com.keyboardy.eventmonitor"
        monitorThread?.qualityOfService = .userInteractive
        monitorThread?.start()

        isMonitoring = true
    }

    func stopMonitoring() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let source = runLoopSource {
            // Signal the run loop to stop
            CFRunLoopSourceInvalidate(source)
        }
        eventTap = nil
        runLoopSource = nil
        monitorThread = nil
        isMonitoring = false
    }
}

/// C-function callback for CGEvent tap. Must be fast -- dispatch heavy work asynchronously.
private func eventTapCallback(
    proxy: CGEventTapProxy,
    type: CGEventType,
    event: CGEvent,
    userInfo: UnsafeMutableRawPointer?
) -> Unmanaged<CGEvent>? {
    // Re-enable tap if it was disabled due to timeout
    guard type != .tapDisabledByTimeout else {
        if let userInfo = userInfo {
            let service = Unmanaged<EventMonitorService>.fromOpaque(userInfo).takeUnretainedValue()
            // Re-enable asynchronously
            // CGEvent.tapEnable(tap: ..., enable: true)
        }
        return Unmanaged.passRetained(event)
    }

    // Fast path: extract minimal info and dispatch
    switch type {
    case .leftMouseDown:
        // Dispatch to handler asynchronously -- do NOT block the tap
        // Extract mouse location, timestamp
        break

    case .keyDown:
        // Extract key code + modifier flags
        // Check if it matches a known shortcut
        break

    default:
        break
    }

    // Always return the event unmodified (listen-only tap)
    return Unmanaged.passRetained(event)
}

enum EventMonitorError: Error {
    case tapCreationFailed
    case accessibilityNotGranted
}
```

**Thread Safety Model**:
- `EventMonitorService` is an `actor` -- all mutable state is protected
- The CGEvent callback is a C function that runs on the monitor thread
- The callback dispatches events to the actor's handler via `Task { await ... }`
- Heavy processing (SwiftData writes, threshold evaluation) happens on cooperative thread pool

### 4.3 Accessibility Service Architecture

The Accessibility Service uses `AXUIElement` to read menu bar structure from any running application.

```swift
import Foundation
import ApplicationServices

actor AccessibilityService: AccessibilityServiceProtocol {

    func isAccessibilityGranted() -> Bool {
        AXIsProcessTrusted()
    }

    func requestAccessibilityAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    func scanMenuBar(for bundleIdentifier: String) async throws -> [DiscoveredShortcut] {
        guard isAccessibilityGranted() else {
            throw AccessibilityError.notTrusted
        }

        // Find the running application by bundle ID
        guard let app = NSRunningApplication.runningApplications(
            withBundleIdentifier: bundleIdentifier
        ).first else {
            throw AccessibilityError.appNotRunning(bundleIdentifier)
        }

        let axApp = AXUIElementCreateApplication(app.processIdentifier)

        // Get the menu bar
        var menuBarRef: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(axApp, kAXMenuBarAttribute as CFString, &menuBarRef)
        guard result == .success, let menuBar = menuBarRef else {
            throw AccessibilityError.noMenuBar(bundleIdentifier)
        }

        // Recursively traverse menu items
        var shortcuts: [DiscoveredShortcut] = []
        traverseMenuItems(element: menuBar as! AXUIElement, path: [], into: &shortcuts)

        return shortcuts
    }

    /// Recursively traverses the menu hierarchy to find items with shortcuts.
    private func traverseMenuItems(
        element: AXUIElement,
        path: [String],
        into shortcuts: inout [DiscoveredShortcut]
    ) {
        // Get children (submenus and menu items)
        var childrenRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &childrenRef) == .success,
              let children = childrenRef as? [AXUIElement] else {
            return
        }

        for child in children {
            // Get the title of this menu item
            var titleRef: CFTypeRef?
            AXUIElementCopyAttributeValue(child, kAXTitleAttribute as CFString, &titleRef)
            let title = titleRef as? String ?? ""

            let currentPath = path + [title]

            // Check for keyboard shortcut
            var cmdCharRef: CFTypeRef?
            var cmdModifiersRef: CFTypeRef?
            let hasChar = AXUIElementCopyAttributeValue(
                child, kAXMenuItemCmdCharAttribute as CFString, &cmdCharRef
            ) == .success
            let hasMods = AXUIElementCopyAttributeValue(
                child, kAXMenuItemCmdModifiersAttribute as CFString, &cmdModifiersRef
            ) == .success

            if hasChar, let keyChar = cmdCharRef as? String, !keyChar.isEmpty {
                let modifiers = (cmdModifiersRef as? Int) ?? 0
                let shortcut = DiscoveredShortcut(
                    actionName: title,
                    menuPath: currentPath.joined(separator: " > "),
                    keyChar: keyChar,
                    modifiers: modifiers
                )
                shortcuts.append(shortcut)
            }

            // Recurse into submenus
            traverseMenuItems(element: child, path: currentPath, into: &shortcuts)
        }
    }

    func menuItemAtMouseLocation() -> MenuItemInfo? {
        // Use AXUIElement under mouse to identify if a menu item was clicked
        let mouseLocation = NSEvent.mouseLocation
        var elementRef: AXUIElement?
        let systemWide = AXUIElementCreateSystemWide()

        // Convert screen coordinates and get element at position
        let result = AXUIElementCopyElementAtPosition(
            systemWide,
            Float(mouseLocation.x),
            Float(mouseLocation.y),
            &elementRef
        )

        guard result == .success, let element = elementRef else { return nil }

        // Check if element is a menu item (AXMenuItem role)
        var roleRef: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef)
        guard let role = roleRef as? String, role == "AXMenuItem" else { return nil }

        // Extract menu item details...
        // (title, shortcut key, modifiers, parent app)
        return nil  // Implementation extracts full MenuItemInfo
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
            return "Accessibility access not granted. Open System Settings > Privacy & Security > Accessibility."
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

### 4.4 HUD Presenter Architecture

The HUD is an `NSPanel` subclass that floats above all other windows without activating (stealing focus). SwiftUI content is hosted inside via `NSHostingView`.

```swift
import AppKit
import SwiftUI

@MainActor
final class HUDPresenter: HUDPresenterProtocol {
    private var panel: HUDPanel?
    private var dismissTimer: Timer?
    private var queue: [ShortcutAction] = []

    private(set) var isHUDVisible = false

    func showHUD(for action: ShortcutAction) async {
        if isHUDVisible {
            queue.append(action)
            return
        }

        let viewModel = HUDViewModel(action: action)
        let contentView = HUDContentView(viewModel: viewModel)

        let panel = HUDPanel(contentView: contentView)
        panel.positionOnScreen(position: currentHUDPosition())

        self.panel = panel
        self.isHUDVisible = true

        // Fade in
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            panel.animator().alphaValue = 1.0
        }

        // Schedule auto-dismiss
        let dismissDuration = UserDefaults.standard.double(forKey: PreferenceKey.hudAutoDismissSeconds)
        let duration = dismissDuration > 0 ? dismissDuration : 4.0
        dismissTimer = Timer.scheduledTimer(withTimeInterval: duration, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.dismissHUD()
            }
        }
    }

    func dismissHUD() {
        guard let panel = panel else { return }

        dismissTimer?.invalidate()
        dismissTimer = nil

        // Fade out
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.2
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            panel.orderOut(nil)
            self?.panel = nil
            self?.isHUDVisible = false

            // Show next queued HUD, if any
            if let next = self?.queue.first {
                self?.queue.removeFirst()
                Task { @MainActor in
                    await self?.showHUD(for: next)
                }
            }
        })
    }

    private func currentHUDPosition() -> HUDPosition {
        let raw = UserDefaults.standard.string(forKey: PreferenceKey.hudPosition) ?? "topRight"
        return HUDPosition(rawValue: raw) ?? .topRight
    }
}
```

**HUDPanel** (NSPanel subclass):

```swift
import AppKit
import SwiftUI

final class HUDPanel: NSPanel {
    init<Content: View>(contentView: Content) {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 120),
            styleMask: [.nonactivatingPanel, .fullSizeContentView, .borderless],
            backing: .buffered,
            defer: true
        )

        // Panel configuration
        self.level = .floating                    // Float above normal windows
        self.isOpaque = false
        self.backgroundColor = .clear
        self.hasShadow = true
        self.collectionBehavior = [
            .canJoinAllSpaces,                    // Visible on all Spaces/desktops
            .fullScreenAuxiliary,                 // Visible alongside fullscreen apps
            .stationary                           // Doesn't move with Mission Control
        ]
        self.isMovableByWindowBackground = false
        self.hidesOnDeactivate = false            // Stay visible when app loses focus
        self.ignoresMouseEvents = false           // Allow dismiss click

        // Glassmorphic background
        let visualEffect = NSVisualEffectView(frame: self.contentRect(forFrameRect: self.frame))
        visualEffect.material = .hudWindow
        visualEffect.state = .active
        visualEffect.blendingMode = .behindWindow
        visualEffect.wantsLayer = true
        visualEffect.layer?.cornerRadius = 16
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

    /// Position the panel on the active screen based on user preference.
    func positionOnScreen(position: HUDPosition) {
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let panelSize = self.frame.size
        let padding: CGFloat = 20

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

    // Allow panel to become key briefly for dismiss interaction,
    // but never activate the application
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
```

### 4.5 ThresholdEngine Implementation

The ThresholdEngine is a pure, stateless evaluator -- it takes action data and preferences, returns a decision. This makes it trivially testable.

```swift
import Foundation

struct ThresholdEngine: ThresholdEngineProtocol {

    func evaluate(action: ShortcutAction) -> ThresholdResult {
        // Read current preferences
        let mouseRateThreshold = UserDefaults.standard.double(forKey: PreferenceKey.mouseRateThreshold)
        let threshold = mouseRateThreshold > 0 ? mouseRateThreshold : 0.70

        let minimumCount = UserDefaults.standard.integer(forKey: PreferenceKey.minimumActionCount)
        let minimum = minimumCount > 0 ? minimumCount : 5

        let cooldownSec = UserDefaults.standard.integer(forKey: PreferenceKey.cooldownSeconds)
        let cooldown = TimeInterval(cooldownSec > 0 ? cooldownSec : 1800)

        // Check if HUD is globally disabled
        let hudEnabled = UserDefaults.standard.bool(forKey: PreferenceKey.hudEnabled)
        guard hudEnabled else {
            return .suppress(reason: .hudDisabled)
        }

        // Check if app is disabled
        if let app = action.app, !app.isEnabled {
            return .suppress(reason: .appDisabled)
        }

        // Condition 1: Mouse rate must exceed threshold
        guard action.mouseRate > threshold else {
            return .suppress(reason: .mouseRateBelowThreshold(
                current: action.mouseRate, threshold: threshold
            ))
        }

        // Condition 2: Sufficient data (minimum action count)
        guard action.totalCount >= minimum else {
            return .suppress(reason: .insufficientData(
                current: action.totalCount, minimum: minimum
            ))
        }

        // Condition 3: Cooldown period elapsed since last HUD
        if let lastHUD = action.lastHUDShownDate {
            let elapsed = Date().timeIntervalSince(lastHUD)
            guard elapsed >= cooldown else {
                return .suppress(reason: .cooldownActive(
                    remainingSeconds: cooldown - elapsed
                ))
            }
        }

        // All conditions met
        return .trigger(reason: "Mouse rate \(Int(action.mouseRate * 100))% exceeds \(Int(threshold * 100))% threshold after \(action.totalCount) uses")
    }
}
```

### 4.6 Menu Bar Controller

```swift
import AppKit
import SwiftUI

@MainActor
final class MenuBarController {
    private var statusItem: NSStatusItem?
    private let viewModel: MenuBarViewModel

    init(viewModel: MenuBarViewModel) {
        self.viewModel = viewModel
    }

    func setup() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        guard let button = statusItem?.button else { return }
        updateTitle()

        // Build dropdown menu
        let menu = NSMenu()

        // Today's efficiency
        let efficiencyItem = NSMenuItem(title: "Today: --%", action: nil, keyEquivalent: "")
        efficiencyItem.isEnabled = false
        menu.addItem(efficiencyItem)

        menu.addItem(NSMenuItem.separator())

        // Top shortcuts to learn (populated dynamically)
        let headerItem = NSMenuItem(title: "Shortcuts to Learn:", action: nil, keyEquivalent: "")
        headerItem.isEnabled = false
        menu.addItem(headerItem)

        // Placeholder items (updated dynamically)
        for _ in 0..<3 {
            let item = NSMenuItem(title: "—", action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }

        menu.addItem(NSMenuItem.separator())

        // Settings
        menu.addItem(NSMenuItem(
            title: "Settings...",
            action: #selector(openSettings),
            keyEquivalent: ","
        ))

        menu.addItem(NSMenuItem.separator())

        // Quit
        menu.addItem(NSMenuItem(
            title: "Quit Keyboardy",
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        ))

        statusItem?.menu = menu

        // Set menu delegate for dynamic updates
        menu.delegate = self
    }

    func updateTitle() {
        guard let button = statusItem?.button else { return }
        let efficiency = viewModel.todayEfficiency
        if efficiency >= 0 {
            button.title = "⌨️ \(Int(efficiency * 100))%"
        } else {
            button.title = "⌨️ --%"
        }
    }

    @objc private func openSettings() {
        // Open the SwiftUI Settings scene
        if #available(macOS 14.0, *) {
            NSApp.activate()
            NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
        } else {
            NSApp.sendAction(Selector(("showPreferencesWindow:")), to: nil, from: nil)
        }
    }
}

extension MenuBarController: NSMenuDelegate {
    nonisolated func menuWillOpen(_ menu: NSMenu) {
        // Update menu items with latest data before display
        Task { @MainActor in
            await viewModel.refreshStats()
            // Update efficiency item, top shortcuts, etc.
        }
    }
}
```

---

## 5. Data Flow

### 5.1 State Management

**State Layers**:

1. **Service State** (Swift actors)
   - Thread-safe mutable state inside service actors
   - Examples: `EventMonitorService.isMonitoring`, `AccessibilityService` scan cache
   - Not directly observed by UI

2. **ViewModel State** (@Observable)
   - Bridges service data to SwiftUI views
   - Examples: `SettingsViewModel.mouseRateThreshold`, `MenuBarViewModel.todayEfficiency`
   - Automatically triggers UI updates via Observation framework

3. **Persistent State** (SwiftData @Query)
   - Used in Settings views for app lists, shortcut tables
   - Automatically observed by SwiftUI
   - Examples: List of TrackedApps, ShortcutActions per app

4. **Preferences State** (UserDefaults / @AppStorage)
   - Simple key-value settings
   - @AppStorage in SwiftUI views for two-way binding
   - Read by services via `UserDefaults.standard`

**ViewModel Example**:

```swift
import Foundation
import Observation

@Observable
@MainActor
final class MenuBarViewModel {
    var todayEfficiency: Double = -1  // -1 means no data
    var trendDirection: TrendDirection = .neutral
    var topActionsToLearn: [ShortcutSuggestion] = []

    private let behaviorService: any BehaviorTrackingServiceProtocol

    init(behaviorService: any BehaviorTrackingServiceProtocol) {
        self.behaviorService = behaviorService
    }

    func refreshStats() async {
        todayEfficiency = await behaviorService.todayEfficiency()
        topActionsToLearn = await behaviorService.topMouseRateActions(limit: 3, appBundleID: nil)
            .map { ShortcutSuggestion(action: $0) }
    }

    enum TrendDirection {
        case up, down, neutral
    }

    struct ShortcutSuggestion: Identifiable {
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
}
```

### 5.2 Data Persistence Strategy

**Local-first, no cloud sync for v1.0.**

| Data Type | Storage | Rationale |
|-----------|---------|-----------|
| TrackedApp, ShortcutAction, ActionEvent | SwiftData | Relational data with queries; needs @Query in Settings UI |
| User preferences (thresholds, HUD settings) | UserDefaults | Simple key-value; @AppStorage in SwiftUI |
| Onboarding completion flag | UserDefaults | Single boolean |
| App icons (cached) | SwiftData (Data blob on TrackedApp) | Small PNG data, avoids filesystem management |

**SwiftData Container Setup**:

```swift
@MainActor
final class ShortcutStore {
    let container: ModelContainer
    let context: ModelContext

    init(inMemory: Bool = false) throws {
        let schema = Schema([TrackedApp.self, ShortcutAction.self, ActionEvent.self])
        let config = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: inMemory  // true for tests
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
        return app
    }

    // MARK: - ShortcutAction Operations

    func upsertShortcuts(_ discovered: [DiscoveredShortcut], for app: TrackedApp) throws {
        for shortcut in discovered {
            let name = shortcut.actionName
            let existing = app.shortcuts.first { $0.actionName == name }
            if let existing {
                // Update if shortcut changed
                existing.shortcutKeyChar = shortcut.keyChar
                existing.shortcutModifiers = shortcut.modifiers
                existing.updatedAt = Date()
            } else {
                // Create new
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
    }

    // MARK: - ActionEvent Operations

    func recordEvent(type: ActionEvent.EventType, action: ShortcutAction, app: TrackedApp) {
        let event = ActionEvent(eventType: type, action: action, app: app)
        context.insert(event)

        // Update denormalized counts
        switch type {
        case .mouse:
            action.totalMouseCount += 1
        case .keyboard:
            action.totalKeyboardCount += 1
        }
        action.updatedAt = Date()
    }

    // MARK: - Maintenance

    func pruneEvents(olderThan days: Int) throws {
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date())!
        let descriptor = FetchDescriptor<ActionEvent>(
            predicate: #Predicate { $0.timestamp < cutoff }
        )
        let old = try context.fetch(descriptor)
        for event in old {
            context.delete(event)
        }
    }
}
```

**Data Migration Strategy**:
- v1.0 uses a single schema version
- SwiftData's lightweight migration handles simple property additions in future versions
- For breaking changes, use `VersionedSchema` and `SchemaMigrationPlan`
- Always test migrations with populated databases before release

**Data Retention**:
- ActionEvent records: 90-day rolling window (configurable)
- Aggregated counts on ShortcutAction: Kept indefinitely (these are just integers)
- TrackedApp records: Kept indefinitely (lightweight)
- Pruning runs daily on app launch

---

## 6. Security & Privacy

### 6.1 Privacy-First Design

Keyboardy's core value proposition depends on monitoring user behavior. This creates a significant trust obligation. The architecture enforces privacy through structural constraints, not just policy.

**Structural Privacy Guarantees**:

1. **No networking code exists in v1.0** -- There is no `URLSession`, no socket, no API client. Data physically cannot leave the machine because there is no code path to transmit it.

2. **No analytics SDKs** -- No Firebase, no Amplitude, no Mixpanel, no crash reporting SDK. Zero telemetry.

3. **No clipboard access** -- Keyboardy never reads clipboard contents. CGEvent tap monitors click coordinates and key codes only.

4. **No keystroke logging** -- The CGEvent tap filters for `leftMouseDown` and specific shortcut key combinations. It does not capture arbitrary text input. The tap callback ignores key events unless they match a known shortcut from the action ledger.

5. **No screen capture** -- Keyboardy does not screenshot or record screen content.

6. **Local-only persistence** -- SwiftData store resides in the app's sandboxed container (`~/Library/Application Support/Keyboardy/`).

### 6.2 Accessibility API Usage

Keyboardy requires Accessibility API access (`AXIsProcessTrusted()`). This is the most sensitive permission the app requests. The architecture minimizes the scope of access:

| What We Access | Why | What We Do NOT Access |
|---|---|---|
| Menu bar structure (titles, hierarchy) | To discover shortcut actions | Window contents |
| Menu item keyboard shortcuts (AXMenuItemCmdChar) | To map actions to key combos | Text fields or input values |
| UI element role at mouse position | To identify menu clicks | Passwords, form data, document text |
| Running application list (NSRunningApplication) | To identify which app is active | File system access, browsing history |

**Data Minimization**:
- Only menu items with keyboard shortcuts are stored. Items without shortcuts are ignored.
- ActionEvent records store only: timestamp, event type (mouse/keyboard), and foreign keys to action and app. No contextual data (file names, document contents, URLs) is captured.
- Mouse coordinates are used transiently to identify the clicked element, then discarded. They are not stored.

### 6.3 Privacy Manifest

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
    <array>
        <!-- We collect usage data (mouse/keyboard event counts) that is NOT
             linked to user identity and NEVER leaves the device -->
    </array>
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

### 6.4 Info.plist Privacy Keys

```xml
<key>NSAccessibilityUsageDescription</key>
<string>Keyboardy needs Accessibility access to read menu bar shortcuts from your apps and track when you use the mouse for actions that have keyboard shortcuts. All data stays on your Mac.</string>
```

### 6.5 Data Deletion

Users can delete their data at multiple granularities:
- **Per-app**: Reset tracking data for a single application (Settings > Apps tab)
- **All data**: Clear all SwiftData records (Settings > General > Reset All Data)
- **Uninstall**: Removing the app removes all data from `~/Library/Application Support/`

---

## 7. Performance Considerations

### 7.1 Performance Budgets

| Metric | Budget | Measurement Method |
|--------|--------|--------------------|
| Background CPU | < 2% average, < 5% peak | Instruments Time Profiler, Activity Monitor |
| Memory (resident) | < 50MB | Instruments Allocations, Activity Monitor |
| HUD appearance latency | < 200ms (trigger to visible) | Instruments signpost measurements |
| Menu bar scan time | < 500ms per application | os.signpost timing around AX traversal |
| Battery impact | < 1% over 8 hours | Instruments Energy Log |
| App launch (cold) | < 1 second | Instruments App Launch |
| SwiftData write latency | < 10ms per event | Profiling around context.insert() |

### 7.2 CGEvent Tap Performance

The CGEvent tap callback is the hottest code path -- it runs for every mouse click and key press system-wide.

**Optimization Strategies**:

1. **Minimal work in callback**: The C callback extracts only the event type and mouse location (or key code), then dispatches to an async handler. No SwiftData access, no AX queries, no string processing in the callback.

2. **Debouncing**: Menu clicks are debounced at 100ms to prevent double-counting rapid clicks.

3. **Fast path rejection**: If the active app is not tracked (disabled or not yet scanned), the event is dropped immediately without further processing.

4. **Dedicated thread**: The CGEvent tap runs on its own CFRunLoop thread with `.userInteractive` QoS, ensuring it never competes with the main thread.

### 7.3 Accessibility API Performance

Menu bar scanning is the second most performance-sensitive operation.

**Optimization Strategies**:

1. **Scan-on-activation, not polling**: Menu bars are scanned when the user switches to an app, not on a timer. This means scanning happens at most once per app switch.

2. **Caching**: Scan results are cached per app (`lastScanDate`). Apps are re-scanned only after 1 hour of inactivity or when the user explicitly requests it.

3. **Background scanning**: AX traversal runs on a background thread (the AccessibilityService is an actor). The main thread is never blocked.

4. **Early termination**: If an app has no menu bar (e.g., menu bar-only utilities), scanning is skipped immediately.

### 7.4 Memory Management

1. **Event pruning**: ActionEvent records older than 90 days are deleted on app launch, preventing unbounded database growth.

2. **Lazy icon loading**: App icons (`iconData` on TrackedApp) are loaded only when the Settings > Apps view is displayed, not at startup.

3. **No image caching layer**: The app renders minimal UI (HUD text + menu bar string). No image caching framework is needed.

4. **SwiftData batch operations**: Pruning and bulk imports use ModelContext batch operations to minimize memory pressure.

### 7.5 Battery Optimization

1. **CGEvent tap is passive**: The `.listenOnly` option means the system does not need to wait for our callback before delivering events to the target application. This is significantly less expensive than an active tap.

2. **No polling**: The app is entirely event-driven. No timers poll for state changes.

3. **Adaptive throttling**: If CPU usage exceeds 5% for 30 seconds, the app temporarily reduces scan frequency and delays non-critical SwiftData writes.

4. **No background networking**: No wake-from-sleep network requests, no push notifications, no background URL sessions.

---

## 8. Testing Strategy

### 8.1 Unit Testing

**Coverage Target**: 80%+ for services and threshold engine, 60%+ overall.

**What to Test**:
- **ThresholdEngine**: All three conditions independently and in combination, edge cases (exactly at threshold, zero counts, nil lastHUD date)
- **BehaviorTrackingService**: Mouse rate calculations, event counting, efficiency aggregation
- **StatisticsEngine**: Daily/weekly efficiency calculations, trend detection
- **KeyCombo**: Display string formatting, AX modifier conversion
- **Data Models**: Computed properties, validation logic, relationship integrity

**Testing Framework**: XCTest (built-in)

**Example -- ThresholdEngine Tests**:

```swift
import XCTest
@testable import Keyboardy

final class ThresholdEngineTests: XCTestCase {
    var sut: ThresholdEngine!

    override func setUp() {
        super.setUp()
        sut = ThresholdEngine()
        // Set known defaults for deterministic tests
        UserDefaults.standard.set(0.70, forKey: PreferenceKey.mouseRateThreshold)
        UserDefaults.standard.set(5, forKey: PreferenceKey.minimumActionCount)
        UserDefaults.standard.set(1800, forKey: PreferenceKey.cooldownSeconds)
        UserDefaults.standard.set(true, forKey: PreferenceKey.hudEnabled)
    }

    override func tearDown() {
        sut = nil
        super.tearDown()
    }

    func testTrigger_AllConditionsMet() throws {
        let action = makeAction(mouseCount: 8, keyboardCount: 2, lastHUD: Date.distantPast)
        // mouseRate = 80%, totalCount = 10, cooldown elapsed

        let result = sut.evaluate(action: action)

        guard case .trigger = result else {
            XCTFail("Expected trigger, got suppress")
            return
        }
    }

    func testSuppress_MouseRateBelowThreshold() throws {
        let action = makeAction(mouseCount: 3, keyboardCount: 7, lastHUD: Date.distantPast)
        // mouseRate = 30%, below 70% threshold

        let result = sut.evaluate(action: action)

        guard case .suppress(let reason) = result,
              case .mouseRateBelowThreshold = reason else {
            XCTFail("Expected suppress due to low mouse rate")
            return
        }
    }

    func testSuppress_InsufficientData() throws {
        let action = makeAction(mouseCount: 3, keyboardCount: 0, lastHUD: Date.distantPast)
        // mouseRate = 100% but totalCount = 3, below minimum of 5

        let result = sut.evaluate(action: action)

        guard case .suppress(let reason) = result,
              case .insufficientData = reason else {
            XCTFail("Expected suppress due to insufficient data")
            return
        }
    }

    func testSuppress_CooldownActive() throws {
        let action = makeAction(mouseCount: 8, keyboardCount: 2, lastHUD: Date())
        // All conditions met except cooldown (lastHUD is now)

        let result = sut.evaluate(action: action)

        guard case .suppress(let reason) = result,
              case .cooldownActive = reason else {
            XCTFail("Expected suppress due to active cooldown")
            return
        }
    }

    // MARK: - Helpers

    private func makeAction(
        mouseCount: Int,
        keyboardCount: Int,
        lastHUD: Date?
    ) -> ShortcutAction {
        let app = TrackedApp(bundleIdentifier: "com.test.app", displayName: "Test App")
        let action = ShortcutAction(
            actionName: "Test Action",
            menuPath: "Edit > Test Action",
            shortcutKeyChar: "T",
            shortcutModifiers: 0,
            app: app
        )
        action.totalMouseCount = mouseCount
        action.totalKeyboardCount = keyboardCount
        action.lastHUDShownDate = lastHUD
        return action
    }
}
```

### 8.2 Integration Testing

**What to Test**:
- **ShortcutStore**: Full SwiftData CRUD operations with in-memory container
- **Event Pipeline**: End-to-end flow from simulated event through BehaviorTrackingService to ThresholdEngine
- **Data Pruning**: Verify old events are correctly deleted and counts remain accurate

**Strategy**: Use in-memory SwiftData containers (`isStoredInMemoryOnly: true`) for fast, isolated integration tests.

```swift
final class ShortcutStoreIntegrationTests: XCTestCase {
    var store: ShortcutStore!

    override func setUp() async throws {
        store = try ShortcutStore(inMemory: true)
    }

    func testFullEventLifecycle() async throws {
        // Create app
        let app = try store.fetchOrCreateApp(bundleID: "com.test", displayName: "Test")

        // Discover shortcuts
        let discovered = [DiscoveredShortcut(
            actionName: "Copy", menuPath: "Edit > Copy", keyChar: "C", modifiers: 0
        )]
        try store.upsertShortcuts(discovered, for: app)

        // Record events
        let action = app.shortcuts.first!
        store.recordEvent(type: .mouse, action: action, app: app)
        store.recordEvent(type: .mouse, action: action, app: app)
        store.recordEvent(type: .keyboard, action: action, app: app)

        // Verify counts
        XCTAssertEqual(action.totalMouseCount, 2)
        XCTAssertEqual(action.totalKeyboardCount, 1)
        XCTAssertEqual(action.mouseRate, 2.0 / 3.0, accuracy: 0.001)
    }
}
```

### 8.3 UI Testing

**Coverage**: Critical paths only (onboarding, settings changes).

**Challenges for macOS menu bar apps**:
- NSStatusItem dropdown menus are difficult to test with XCUITest
- NSPanel (HUD) may not be discoverable by XCUIApplication
- Accessibility permissions cannot be granted programmatically in tests

**Strategy**:
- Use XCUITest for the Settings window (standard SwiftUI views)
- Use manual testing + snapshot tests for HUD appearance
- Use automated scripts for menu bar dropdown validation

### 8.4 Mocking Strategy

**Protocol-Based Mocking**: Every service protocol gets a mock implementation for tests.

```swift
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

final class MockEventMonitorService: EventMonitorServiceProtocol {
    var isMonitoring = false
    var startCallCount = 0

    func startMonitoring(handler: @escaping @Sendable (MonitoredEvent) -> Void) throws {
        startCallCount += 1
        isMonitoring = true
    }

    func stopMonitoring() {
        isMonitoring = false
    }
}
```

**Dependency Injection**: Services are injected via initializer parameters with production defaults.

```swift
// In AppCoordinator
init(
    accessibilityService: any AccessibilityServiceProtocol = AccessibilityService(),
    eventMonitorService: any EventMonitorServiceProtocol = EventMonitorService(),
    // ...
) {
    self.accessibilityService = accessibilityService
    self.eventMonitorService = eventMonitorService
}
```

---

## 9. Deployment & Distribution

### 9.1 Build Configurations

**Debug**:
- Optimization: None (`-Onone`)
- Assertions: Enabled
- Logging: Verbose (all os.log levels)
- Strict concurrency checking: Complete (Swift 6 mode)
- Accessibility: Simulated with mock service in Xcode previews

**Release**:
- Optimization: Speed (`-O`)
- Assertions: Disabled
- Logging: Errors and faults only
- Strip debug symbols: Yes
- Code signing: Developer ID Application
- Hardened runtime: Enabled (required for notarization)

### 9.2 Code Signing & Notarization

Keyboardy is distributed as a **direct download** (not Mac App Store) because:
1. CGEvent taps require the Accessibility entitlement, which is restricted in App Store sandboxing
2. Full AXUIElement access works more reliably outside the sandbox
3. Direct distribution allows faster iteration without App Store review

**Signing Configuration**:
```
Code Signing Identity: Developer ID Application: [Team Name] ([Team ID])
Hardened Runtime: YES
Entitlements:
  - com.apple.security.accessibility (Accessibility API)
```

**Entitlements** (`Keyboardy.entitlements`):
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

**Notarization Pipeline** (via `notarytool`):
```bash
# Build archive
xcodebuild archive -scheme Keyboardy -archivePath build/Keyboardy.xcarchive

# Export
xcodebuild -exportArchive -archivePath build/Keyboardy.xcarchive \
  -exportPath build/ -exportOptionsPlist ExportOptions.plist

# Notarize
xcrun notarytool submit build/Keyboardy.dmg \
  --apple-id "$APPLE_ID" --team-id "$TEAM_ID" --password "$APP_PASSWORD" --wait

# Staple
xcrun stapler staple build/Keyboardy.dmg
```

### 9.3 CI/CD Pipeline

**GitHub Actions** with macOS runner:

```yaml
name: Build & Notarize
on:
  push:
    tags: ['v*']

jobs:
  build:
    runs-on: macos-15
    steps:
      - uses: actions/checkout@v4

      - name: Set up Xcode
        uses: maxim-lobanov/setup-xcode@v1
        with:
          xcode-version: '16.0'

      - name: Run Tests
        run: |
          xcodebuild clean test \
            -scheme Keyboardy \
            -destination 'platform=macOS'

      - name: Build Release
        run: |
          xcodebuild archive \
            -scheme Keyboardy \
            -archivePath build/Keyboardy.xcarchive \
            -configuration Release

      - name: Notarize
        env:
          APPLE_ID: ${{ secrets.APPLE_ID }}
          TEAM_ID: ${{ secrets.TEAM_ID }}
          APP_PASSWORD: ${{ secrets.APP_SPECIFIC_PASSWORD }}
        run: |
          # Export, notarize, staple (script)

      - name: Create Release
        uses: softprops/action-gh-release@v2
        with:
          files: build/Keyboardy.dmg
```

### 9.4 Auto-Update (Future)

For v1.0, users download and update manually. v1.1 will add Sparkle framework for automatic updates:
- **Sparkle** (https://sparkle-project.org/) -- industry-standard macOS update framework
- Uses appcast XML feed hosted on static site
- EdDSA signature verification for update integrity
- Delta updates for bandwidth efficiency

---

## 10. Technical Risks & Mitigations

### Risk 1: SwiftData Maturity on macOS 14

**Risk**: SwiftData was introduced in macOS 14. It may have bugs, especially around concurrent access from multiple threads (CGEvent callback thread + main thread + background actors).
**Impact**: Data corruption, crashes, or lost tracking data.
**Probability**: Medium.
**Mitigation**:
- Use a single `ModelContext` on the main actor for all writes (serialized access)
- Background services dispatch writes to the main actor via `Task { @MainActor in ... }`
- Comprehensive integration tests with in-memory containers
- Implement data backup before schema migrations
**Fallback**: Replace SwiftData with raw SQLite (via GRDB.swift) if critical issues arise. The `ShortcutStore` abstraction layer isolates all persistence code.

### Risk 2: CGEvent Tap System Disabling

**Risk**: macOS automatically disables CGEvent taps if the callback takes too long (> ~1 second) or if the user revokes Accessibility permission.
**Impact**: Behavior tracking stops silently.
**Probability**: Low (with proper implementation).
**Mitigation**:
- Handle `tapDisabledByTimeout` event type and re-enable the tap immediately
- Keep callback execution under 1ms (dispatch all heavy work asynchronously)
- Monitor tap state with a periodic health check (every 60 seconds)
- Show menu bar indicator if monitoring is interrupted
**Fallback**: If CGEvent tap cannot be restored, fall back to `NSEvent.addGlobalMonitorForEvents` (less capable but does not require tap creation).

### Risk 3: Accessibility API Inconsistencies

**Risk**: Not all applications expose their menu bar correctly via the Accessibility API. Some apps use custom menu implementations, dynamic menus, or non-standard AX attributes.
**Impact**: Incomplete shortcut discovery for certain applications.
**Probability**: Medium (most standard apps work; Electron apps and games may not).
**Mitigation**:
- Graceful degradation: Log which apps fail scanning and skip them
- Implement app-specific workarounds for popular apps (VS Code, Chrome, etc.) if needed
- Allow users to see which apps are successfully tracked in Settings
- Re-scan on app activation to catch dynamic menu changes
**Fallback**: For apps that cannot be scanned via AX API, v1.1 could add a curated shortcut fallback database for the top 20 apps.

### Risk 4: Privacy Perception and Trust

**Risk**: Users may be uncomfortable granting Accessibility access to an app that monitors their mouse and keyboard behavior, especially given macOS's security messaging around Accessibility.
**Impact**: Poor onboarding completion rate (target: > 80%).
**Probability**: Medium.
**Mitigation**:
- Clear, honest onboarding messaging explaining exactly what is accessed and what is not
- "All data stays on your Mac" prominently displayed
- Settings transparency panel showing exactly what data exists
- One-click data deletion
- No network code in the binary (verifiable)
- Open-source the Accessibility scanning module (builds trust, competitive moat is in behavioral engine)

### Risk 5: macOS Version API Changes

**Risk**: Apple could change or deprecate the Accessibility API, CGEvent tap behavior, or NSPanel capabilities in future macOS versions.
**Impact**: App functionality breaks on new macOS.
**Probability**: Low (these APIs have been stable for 10+ years).
**Mitigation**:
- Test on macOS betas immediately when released (WWDC each June)
- Pin minimum deployment target to macOS 14; test through macOS 16+
- Maintain abstraction layers (service protocols) so implementations can be swapped without architectural changes
- Monitor Apple developer forums and release notes for deprecation warnings

### Risk 6: App Nap and Background Throttling

**Risk**: macOS may throttle Keyboardy's background processing via App Nap, reducing CGEvent tap responsiveness.
**Impact**: Delayed or missed event tracking.
**Probability**: Low (LSUIElement agents with active event taps are typically exempt from App Nap).
**Mitigation**:
- The CGEvent tap's CFRunLoop activity prevents App Nap by default
- If needed, disable App Nap explicitly via `ProcessInfo.processInfo.beginActivity(options: [.userInitiated], reason: "Event monitoring")`
- Monitor for App Nap interference during beta testing

---

## 11. Future Considerations

### Phase 2 Enhancements (v1.1)

1. **Keyboard Efficiency Scorecard**: Detailed analytics dashboard in a new window (not Settings). Per-app breakdown, daily/weekly/monthly charts, "shortcuts learned" counter.
2. **Web Leaderboard**: Requires adding a networking layer (`URLSession` + API client), user opt-in, anonymized profile creation. Architecture supports this cleanly -- add a `LeaderboardService` conforming to a protocol, inject into `AppCoordinator`.
3. **Spaced Repetition**: HUD reminders for shortcuts not used in X days. Extend `ThresholdEngine` with a `SpacedRepetitionEvaluator` that checks dormant shortcuts.
4. **Auto-Update**: Integrate Sparkle framework for seamless background updates with appcast feed.
5. **Setapp Distribution**: Requires Setapp SDK integration and separate build target with Setapp licensing.

### Phase 3 Enhancements (v1.2)

1. **Toolbar Button Mapping**: Extend `AccessibilityService` to identify toolbar buttons (AXToolbar, AXButton) and map them to equivalent menu actions.
2. **Focused Learning Sessions**: New window with interactive shortcut drills based on user's weakest shortcuts.
3. **Localization**: Extract all user-facing strings. Shortcut key symbols are universal (modifier glyphs), but action names are locale-dependent.
4. **Export/Share**: Generate PDF efficiency reports. Requires adding a small rendering pipeline.

### Technology Updates to Monitor

- **SwiftData improvements**: Apple typically improves new frameworks significantly in year 2. Watch WWDC 2026 for concurrency improvements, new query capabilities.
- **Swift 6 strict concurrency**: The architecture uses actors and Sendable types throughout, ready for full Swift 6 strict mode.
- **Accessibility API evolution**: Any new AX attributes or capabilities in future macOS versions.
- **SwiftUI on macOS**: macOS-specific SwiftUI improvements (better NSPanel integration, menu bar scene improvements).

---

## 12. Success Metrics

**Technical KPIs**:

| Metric | Target | Measurement |
|--------|--------|-------------|
| Crash-free rate | > 99.5% | Manual crash logs (no analytics SDK in v1.0) |
| Background CPU | < 2% average | Activity Monitor spot checks during beta |
| Memory (resident) | < 50MB | Activity Monitor spot checks |
| HUD latency | < 200ms | os.signpost instrumentation |
| Menu bar scan | < 500ms | os.signpost instrumentation |
| Test coverage (services) | > 80% | Xcode code coverage report |
| Test coverage (overall) | > 60% | Xcode code coverage report |
| Build time (clean) | < 2 minutes | CI pipeline timing |
| Binary size | < 10MB | Archive inspection |

**Monitoring** (without third-party analytics):
- **os.log** for structured logging with subsystems (`com.keyboardy.accessibility`, `com.keyboardy.events`, `com.keyboardy.hud`)
- **os.signpost** for performance measurement of critical paths
- **MetricKit** for system-level performance and crash diagnostics (macOS 14+)
- **Console.app** for real-time log inspection during development
- **Xcode Organizer** for crash reports from notarized builds (Apple collects these automatically)

---

## Appendix A: Coding Standards

### Swift Style Guide
- Follow [Swift.org API Design Guidelines](https://swift.org/documentation/api-design-guidelines/)
- Use SwiftLint with a project `.swiftlint.yml`
- Naming conventions:
  - Types: `PascalCase` (e.g., `ThresholdEngine`, `TrackedApp`)
  - Variables/functions: `camelCase` (e.g., `mouseRate`, `evaluateThreshold()`)
  - Constants: `camelCase` (e.g., `defaultCooldown`, not `DEFAULT_COOLDOWN`)
  - Protocols: `PascalCase` with `Protocol` suffix for service interfaces (e.g., `AccessibilityServiceProtocol`)

### Concurrency Standards
- All service types are `actor` or `@MainActor`-isolated
- All types passed between actors must be `Sendable`
- Never use `@unchecked Sendable` without a documented reason
- Use `async/await` exclusively -- no completion handlers, no Combine for new code
- Mark all UI updates with `@MainActor`

### AppKit/SwiftUI Boundary
- SwiftUI is used only for: Settings views, HUD content view, Onboarding content view
- AppKit is used for: NSPanel, NSStatusItem, NSMenu, NSHostingView, NSApplicationDelegate
- The boundary is always: AppKit container hosts SwiftUI content via `NSHostingView`
- Never use `NSViewRepresentable` -- go the other direction (SwiftUI inside AppKit)

### Error Handling
- Services throw typed errors (e.g., `AccessibilityError`, `EventMonitorError`)
- View models catch errors and surface user-friendly messages
- All errors are logged with `os.log` at `.error` level
- Never use `try!` or `fatalError` in production paths (only in SwiftData container init, which is a genuine unrecoverable error)

---

## Appendix B: Key macOS API Reference

| API | Framework | Purpose in Keyboardy |
|-----|-----------|---------------------|
| `AXUIElementCreateApplication()` | ApplicationServices | Create AX reference to a running app |
| `AXUIElementCopyAttributeValue()` | ApplicationServices | Read attributes from AX elements |
| `kAXMenuBarAttribute` | ApplicationServices | Get an app's menu bar element |
| `kAXMenuItemCmdCharAttribute` | ApplicationServices | Get shortcut key character |
| `kAXMenuItemCmdModifiersAttribute` | ApplicationServices | Get shortcut modifier flags |
| `AXIsProcessTrusted()` | ApplicationServices | Check Accessibility permission |
| `CGEvent.tapCreate()` | CoreGraphics | Create event tap for mouse/keyboard |
| `CGEventTapLocation.cgSessionEventTap` | CoreGraphics | Session-level event interception |
| `NSStatusBar.system.statusItem()` | AppKit | Create menu bar icon |
| `NSPanel` | AppKit | Floating non-activating window for HUD |
| `NSVisualEffectView` | AppKit | Glassmorphic blur effect |
| `NSHostingView` | SwiftUI/AppKit bridge | Host SwiftUI inside NSPanel |
| `NSWorkspace.shared` | AppKit | Detect active app, app launches |
| `NSRunningApplication` | AppKit | Query running applications |
| `SMAppService.mainApp` | ServiceManagement | Launch at login registration |
| `ModelContainer` / `ModelContext` | SwiftData | Persistence layer |

---

## Appendix C: Glossary

- **AXUIElement**: macOS Accessibility API type representing a UI element in any application
- **CGEvent Tap**: A low-level mechanism to intercept mouse and keyboard events before they reach applications
- **LSUIElement**: Info.plist key that makes an app run as an agent (no Dock icon, no main menu bar)
- **NSPanel**: An AppKit window subclass designed for auxiliary floating panels
- **NSVisualEffectView**: AppKit view that provides the system vibrancy/blur effects
- **Glassmorphic**: Visual design pattern using frosted glass blur effect and transparency
- **Action Ledger**: Keyboardy's per-app record of mouse vs. keyboard usage for each tracked action
- **Mouse Rate**: `mouse_events / (mouse_events + keyboard_events)` for a given action
- **Three-Condition Gate**: The threshold logic requiring mouse rate + minimum count + cooldown elapsed before showing a HUD

---

**Document History**:

| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0.0 | 2026-02-20 | Technical Architect | Initial architecture design |
