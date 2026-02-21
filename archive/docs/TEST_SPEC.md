# Test Specification: Keyboardy

**Version**: 1.0.0
**Last Updated**: 2026-02-20
**Status**: Draft
**QA Engineer**: QA Engineer AI
**Platform**: macOS 14.0 (Sonoma)+

---

## 1. Test Strategy

### 1.1 Test Pyramid

Our testing approach follows the test pyramid, adapted for a macOS menu bar agent app that relies heavily on system-level APIs (Accessibility API, CGEvent taps) which cannot be directly invoked in a standard XCTest sandbox.

```
         /\
        /  \  UI Tests (10%)
       /    \  Settings window, onboarding, menu bar dropdown
      /------\
     /        \  Integration Tests (20%)
    /          \  Service pipelines, SwiftData persistence, threshold chains
   /------------\
  /              \  Unit Tests (70%)
 /                \  ViewModels, ThresholdEngine, BehaviorTrackingService, models
/------------------\
```

**Rationale**:
- **Unit Tests (70%)**: Fast, reliable, no system permissions needed. All business logic is tested behind protocol abstractions that mock Accessibility API and CGEvent tap.
- **Integration Tests (20%)**: Test component pipelines (AccessibilityService + ShortcutStore, EventMonitor + BehaviorTracker, ThresholdEngine + HUDPresenter) using in-memory SwiftData containers.
- **UI Tests (10%)**: Limited to SwiftUI Settings window and menu bar dropdown. The HUD (NSPanel) is not testable via XCUITest; verified manually and via integration tests.

### 1.2 Testing Levels

**Level 1: Unit Testing**
- **Scope**: Individual functions, methods, ViewModels, models, ThresholdEngine, BehaviorTrackingService calculations
- **Tools**: XCTest, protocol-based mocks
- **Run Frequency**: On every commit (CI/CD)
- **Target Coverage**: 80%+ code coverage on business logic

**Level 2: Integration Testing**
- **Scope**: Multi-component pipelines with in-memory SwiftData
- **Tools**: XCTest with MockAccessibilityService, MockEventMonitor, in-memory ModelContainer
- **Run Frequency**: On every PR merge
- **Target Coverage**: All critical data flows

**Level 3: UI Testing**
- **Scope**: Settings window (SwiftUI), menu bar dropdown interactions
- **Tools**: XCUITest (limited -- see Section 1.5 for macOS-specific constraints)
- **Run Frequency**: Before release
- **Target Coverage**: All P0 user flows that can be automated

**Level 4: Manual Testing**
- **Scope**: HUD appearance/positioning, Accessibility permission flow, real-app shortcut discovery, full-screen suppression, multi-display behavior
- **Tools**: Manual execution with checklist, Xcode Instruments
- **Run Frequency**: Before each release
- **Target Coverage**: Full app walkthrough including system-level interactions

### 1.3 Test Environments

**Development**:
- Local Xcode testing on macOS 14.0+
- In-memory SwiftData (ModelConfiguration with isStoredInMemoryOnly: true)
- Protocol-based mocks for Accessibility API and CGEvent tap
- Fast feedback loop (~seconds per test run)

**Staging**:
- Notarized direct-download DMG build
- Real Accessibility permissions granted
- Real-app shortcut discovery
- Pre-release validation on Apple Silicon and Intel Macs

**Production**:
- Notarized release build
- Real user monitoring via crash-free rate tracking
- Performance monitoring via Xcode Organizer metrics

### 1.4 Testing Tools

| Tool | Purpose | When to Use |
|------|---------|-------------|
| XCTest | Unit and integration tests | Always |
| XCUITest | Settings window, menu bar dropdown | Critical SwiftUI flows |
| XCTest Metrics | Performance benchmarking (CPU, memory, wall clock) | Every release candidate |
| Xcode Instruments | CPU profiling, memory leaks, energy impact | Optimization phase |
| Accessibility Inspector | VoiceOver audit, element labels | Every release |
| Activity Monitor | Background CPU/memory validation | Manual performance checks |

### 1.5 macOS-Specific Testing Constraints

Keyboardy is a **menu bar agent app** (LSUIElement = true) that depends on system-level APIs requiring special permissions. This creates unique testing challenges:

| Constraint | Impact | Mitigation Strategy |
|------------|--------|---------------------|
| `AXUIElement` requires Accessibility permission | Cannot call real API in CI/CD | Protocol-based `AccessibilityServiceProtocol` with mock implementation |
| `CGEvent` tap requires Accessibility permission | Cannot intercept real events in tests | Protocol-based `EventMonitorProtocol` with mock implementation |
| `NSPanel` HUD is not an XCUITest-accessible window | Cannot automate HUD assertions via XCUITest | Integration test verifies HUDPresenter is called; manual test verifies visual appearance |
| `NSStatusItem` menu bar icon has limited XCUITest support | Menu bar interactions are fragile in automation | Test dropdown content via unit tests on the ViewModel; light XCUITest for existence checks |
| LSUIElement = true means no Dock icon | App activation behavior differs from standard apps | Manual verification of lifecycle behavior |
| SwiftData requires ModelContainer | Tests must not share persistent state | In-memory ModelContainer created per test case |

---

## 2. Protocol-Based Mocking Architecture

The core testing strategy for Keyboardy depends on protocol abstractions that allow unit and integration tests to run without system permissions. Every service that touches a macOS system API is defined behind a protocol.

### 2.1 AccessibilityServiceProtocol

```swift
// MARK: - Protocol Definition

/// Abstracts macOS Accessibility API interactions for testability.
/// Production implementation uses AXUIElement; test implementation returns canned data.
protocol AccessibilityServiceProtocol {
    /// Check if the process has Accessibility permission.
    func isAccessibilityTrusted() -> Bool

    /// Scan the menu bar of the given application and return discovered shortcuts.
    func scanMenuBar(for bundleID: String) async throws -> [DiscoveredShortcut]

    /// Get the currently focused application's bundle ID.
    func focusedApplicationBundleID() -> String?
}

/// Represents a shortcut discovered from a menu bar scan.
struct DiscoveredShortcut: Equatable {
    let actionName: String
    let menuPath: String
    let keyEquivalent: String
    let modifierFlags: NSEvent.ModifierFlags
}

// MARK: - Mock Implementation

final class MockAccessibilityService: AccessibilityServiceProtocol {
    var isTrusted: Bool = true
    var shortcutsToReturn: [String: [DiscoveredShortcut]] = [:]  // keyed by bundleID
    var focusedBundleID: String? = "com.apple.TextEdit"
    var scanCallCount: Int = 0
    var shouldThrowOnScan: Bool = false

    func isAccessibilityTrusted() -> Bool {
        return isTrusted
    }

    func scanMenuBar(for bundleID: String) async throws -> [DiscoveredShortcut] {
        scanCallCount += 1
        if shouldThrowOnScan {
            throw AccessibilityError.scanFailed(bundleID)
        }
        return shortcutsToReturn[bundleID] ?? []
    }

    func focusedApplicationBundleID() -> String? {
        return focusedBundleID
    }
}

enum AccessibilityError: Error, Equatable {
    case notTrusted
    case scanFailed(String)
    case noMenuBar
}
```

### 2.2 EventMonitorProtocol

```swift
// MARK: - Protocol Definition

/// Abstracts CGEvent tap and NSEvent monitoring for testability.
protocol EventMonitorProtocol {
    /// Start monitoring global mouse and keyboard events.
    func startMonitoring()

    /// Stop monitoring.
    func stopMonitoring()

    /// Whether monitoring is currently active.
    var isMonitoring: Bool { get }

    /// Delegate that receives parsed events.
    var delegate: EventMonitorDelegate? { get set }
}

protocol EventMonitorDelegate: AnyObject {
    /// Called when a mouse click on a menu item is detected.
    func didDetectMenuClick(actionName: String, bundleID: String)

    /// Called when a keyboard shortcut matching a tracked action is detected.
    func didDetectKeyboardShortcut(keyEquivalent: String, modifiers: NSEvent.ModifierFlags, bundleID: String)
}

// MARK: - Mock Implementation

final class MockEventMonitor: EventMonitorProtocol {
    var isMonitoring: Bool = false
    weak var delegate: EventMonitorDelegate?
    var startCallCount: Int = 0
    var stopCallCount: Int = 0

    func startMonitoring() {
        startCallCount += 1
        isMonitoring = true
    }

    func stopMonitoring() {
        stopCallCount += 1
        isMonitoring = false
    }

    /// Test helper: simulate a mouse click on a menu item.
    func simulateMenuClick(actionName: String, bundleID: String) {
        delegate?.didDetectMenuClick(actionName: actionName, bundleID: bundleID)
    }

    /// Test helper: simulate a keyboard shortcut press.
    func simulateKeyboardShortcut(keyEquivalent: String, modifiers: NSEvent.ModifierFlags, bundleID: String) {
        delegate?.didDetectKeyboardShortcut(
            keyEquivalent: keyEquivalent,
            modifiers: modifiers,
            bundleID: bundleID
        )
    }
}
```

### 2.3 HUDPresenterProtocol

```swift
// MARK: - Protocol Definition

/// Abstracts HUD presentation for testability.
/// Production implementation creates NSPanel; test implementation records calls.
protocol HUDPresenterProtocol {
    /// Show the HUD with the given content.
    func showHUD(content: HUDContent)

    /// Dismiss the currently visible HUD.
    func dismissHUD()

    /// Whether a HUD is currently visible.
    var isHUDVisible: Bool { get }
}

struct HUDContent: Equatable {
    let actionName: String
    let shortcutDisplay: String  // e.g., "Cmd+Shift+H"
    let mouseRatePercentage: Int
    let appName: String
}

// MARK: - Mock Implementation

final class MockHUDPresenter: HUDPresenterProtocol {
    var isHUDVisible: Bool = false
    var showCallCount: Int = 0
    var dismissCallCount: Int = 0
    var lastShownContent: HUDContent?
    var allShownContents: [HUDContent] = []

    func showHUD(content: HUDContent) {
        showCallCount += 1
        isHUDVisible = true
        lastShownContent = content
        allShownContents.append(content)
    }

    func dismissHUD() {
        dismissCallCount += 1
        isHUDVisible = false
    }
}
```

### 2.4 SwiftData In-Memory Test Helper

```swift
import SwiftData

/// Creates an in-memory ModelContainer for test isolation.
/// Each test case gets a fresh container with no persisted state.
enum TestModelContainer {
    static func create() throws -> ModelContainer {
        let schema = Schema([
            TrackedApp.self,
            ShortcutAction.self,
            ActionEvent.self
        ])
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true
        )
        return try ModelContainer(
            for: schema,
            configurations: [configuration]
        )
    }
}

/// Base class for tests that need SwiftData access.
class SwiftDataTestCase: XCTestCase {
    var modelContainer: ModelContainer!
    var modelContext: ModelContext!

    override func setUp() {
        super.setUp()
        modelContainer = try! TestModelContainer.create()
        modelContext = ModelContext(modelContainer)
    }

    override func tearDown() {
        modelContext = nil
        modelContainer = nil
        super.tearDown()
    }
}
```

---

## 3. Unit Test Cases

### 3.1 Data Model Tests

#### Test Suite: TrackedApp Model

**File**: `KeyboardyTests/ModelTests/TrackedAppTests.swift`

| Test Case | Setup | Input | Expected Output | Priority |
|-----------|-------|-------|-----------------|----------|
| testTrackedAppInitialization | None | bundleID: "com.apple.Xcode", displayName: "Xcode" | TrackedApp created with UUID, isEnabled = true, lastScanDate = nil, appIcon = nil | P0 |
| testTrackedAppInitialization_DefaultEnabled | None | bundleID: "com.apple.Safari" | isEnabled defaults to true | P0 |
| testTrackedAppDisable | TrackedApp instance | Set isEnabled = false | isEnabled is false | P0 |
| testTrackedAppUpdateScanDate | TrackedApp instance | Set lastScanDate = Date() | lastScanDate updated | P1 |
| testTrackedAppRelationship_Shortcuts | TrackedApp with 3 ShortcutActions | Access shortcuts property | Returns 3 ShortcutActions | P0 |
| testTrackedAppRelationship_EmptyShortcuts | New TrackedApp | Access shortcuts property | Returns empty array | P1 |
| testTrackedAppEquality_SameBundleID | Two TrackedApps with same bundleID | Compare | Equal by bundleID | P1 |
| testTrackedAppPersistence_SaveAndFetch | In-memory ModelContainer | Insert TrackedApp, save, fetch | TrackedApp retrieved with all properties intact | P0 |
| testTrackedAppPersistence_CascadeDelete | TrackedApp with ShortcutActions | Delete TrackedApp | Associated ShortcutActions also deleted | P0 |

**Implementation Example**:

```swift
import XCTest
import SwiftData
@testable import Keyboardy

final class TrackedAppTests: SwiftDataTestCase {
    // Test: TrackedApp initialization creates valid object with defaults
    func testTrackedAppInitialization() {
        // Given / When
        let app = TrackedApp(bundleID: "com.apple.Xcode", displayName: "Xcode")

        // Then
        XCTAssertNotNil(app.id)
        XCTAssertEqual(app.bundleID, "com.apple.Xcode")
        XCTAssertEqual(app.displayName, "Xcode")
        XCTAssertTrue(app.isEnabled)
        XCTAssertNil(app.lastScanDate)
        XCTAssertNil(app.appIcon)
        XCTAssertTrue(app.shortcuts.isEmpty)
    }

    // Test: TrackedApp can be disabled
    func testTrackedAppDisable() {
        // Given
        let app = TrackedApp(bundleID: "com.apple.Xcode", displayName: "Xcode")
        XCTAssertTrue(app.isEnabled)

        // When
        app.isEnabled = false

        // Then
        XCTAssertFalse(app.isEnabled)
    }

    // Test: TrackedApp persists and fetches correctly with SwiftData
    func testTrackedAppPersistence_SaveAndFetch() throws {
        // Given
        let app = TrackedApp(bundleID: "com.apple.Xcode", displayName: "Xcode")
        modelContext.insert(app)

        // When
        try modelContext.save()
        let descriptor = FetchDescriptor<TrackedApp>(
            predicate: #Predicate { $0.bundleID == "com.apple.Xcode" }
        )
        let fetched = try modelContext.fetch(descriptor)

        // Then
        XCTAssertEqual(fetched.count, 1)
        XCTAssertEqual(fetched.first?.displayName, "Xcode")
        XCTAssertTrue(fetched.first?.isEnabled ?? false)
    }

    // Test: Deleting TrackedApp cascades to ShortcutActions
    func testTrackedAppPersistence_CascadeDelete() throws {
        // Given
        let app = TrackedApp(bundleID: "com.apple.Xcode", displayName: "Xcode")
        let shortcut = ShortcutAction(
            actionName: "Copy",
            menuPath: "Edit > Copy",
            shortcutKeyCombo: "C",
            modifierFlags: .command,
            associatedApp: app
        )
        modelContext.insert(app)
        modelContext.insert(shortcut)
        try modelContext.save()

        // When
        modelContext.delete(app)
        try modelContext.save()

        // Then
        let appDescriptor = FetchDescriptor<TrackedApp>()
        let shortcutDescriptor = FetchDescriptor<ShortcutAction>()
        let apps = try modelContext.fetch(appDescriptor)
        let shortcuts = try modelContext.fetch(shortcutDescriptor)
        XCTAssertEqual(apps.count, 0)
        XCTAssertEqual(shortcuts.count, 0, "ShortcutActions should be cascade-deleted")
    }
}
```

---

#### Test Suite: ShortcutAction Model

**File**: `KeyboardyTests/ModelTests/ShortcutActionTests.swift`

| Test Case | Setup | Input | Expected Output | Priority |
|-----------|-------|-------|-----------------|----------|
| testShortcutActionInitialization | TrackedApp | actionName: "Copy", menuPath: "Edit > Copy", keyCombo: "C", modifiers: .command | ShortcutAction created with all properties, linked to app | P0 |
| testShortcutActionDisplayString | ShortcutAction with Cmd+Shift+H | Access displayString | Returns "Cmd+Shift+H" or symbol equivalent | P0 |
| testShortcutActionDisplayString_SingleModifier | ShortcutAction with Cmd+C | Access displayString | Returns "Cmd+C" | P0 |
| testShortcutActionDisplayString_MultipleModifiers | ShortcutAction with Cmd+Opt+Shift+K | Access displayString | Returns all modifiers in correct order | P1 |
| testShortcutActionRelationship_Events | ShortcutAction with 5 ActionEvents | Access events property | Returns 5 ActionEvents | P0 |
| testShortcutActionRelationship_App | ShortcutAction linked to TrackedApp | Access associatedApp | Returns the correct TrackedApp | P0 |
| testShortcutActionPersistence_SaveAndFetch | In-memory ModelContainer | Insert, save, fetch | All properties intact | P0 |
| testShortcutActionMouseRate_AllMouse | ShortcutAction with 10 mouse events, 0 keyboard | Compute mouseRate | Returns 100 | P0 |
| testShortcutActionMouseRate_AllKeyboard | ShortcutAction with 0 mouse events, 10 keyboard | Compute mouseRate | Returns 0 | P0 |
| testShortcutActionMouseRate_Mixed | ShortcutAction with 7 mouse events, 3 keyboard | Compute mouseRate | Returns 70 | P0 |
| testShortcutActionMouseRate_NoEvents | ShortcutAction with 0 events | Compute mouseRate | Returns 0 (no division by zero) | P0 |
| testShortcutActionTotalCount | ShortcutAction with 15 events | Compute totalCount | Returns 15 | P1 |

**Implementation Example**:

```swift
import XCTest
import SwiftData
@testable import Keyboardy

final class ShortcutActionTests: SwiftDataTestCase {
    var trackedApp: TrackedApp!

    override func setUp() {
        super.setUp()
        trackedApp = TrackedApp(bundleID: "com.apple.Xcode", displayName: "Xcode")
        modelContext.insert(trackedApp)
    }

    override func tearDown() {
        trackedApp = nil
        super.tearDown()
    }

    // Test: Mouse rate calculation with mixed events
    func testShortcutActionMouseRate_Mixed() throws {
        // Given
        let action = ShortcutAction(
            actionName: "Find and Replace",
            menuPath: "Edit > Find and Replace",
            shortcutKeyCombo: "H",
            modifierFlags: [.command, .shift],
            associatedApp: trackedApp
        )
        modelContext.insert(action)

        // Add 7 mouse events and 3 keyboard events
        for _ in 0..<7 {
            let event = ActionEvent(
                timestamp: Date(),
                eventType: .mouse,
                associatedAction: action,
                associatedApp: trackedApp
            )
            modelContext.insert(event)
        }
        for _ in 0..<3 {
            let event = ActionEvent(
                timestamp: Date(),
                eventType: .keyboard,
                associatedAction: action,
                associatedApp: trackedApp
            )
            modelContext.insert(event)
        }
        try modelContext.save()

        // When
        let mouseRate = action.mouseRate

        // Then
        XCTAssertEqual(mouseRate, 70, "Mouse rate should be 70% (7 mouse / 10 total)")
    }

    // Test: Mouse rate with zero events does not divide by zero
    func testShortcutActionMouseRate_NoEvents() {
        // Given
        let action = ShortcutAction(
            actionName: "Copy",
            menuPath: "Edit > Copy",
            shortcutKeyCombo: "C",
            modifierFlags: .command,
            associatedApp: trackedApp
        )

        // When
        let mouseRate = action.mouseRate

        // Then
        XCTAssertEqual(mouseRate, 0, "Mouse rate should be 0 when there are no events")
    }
}
```

---

#### Test Suite: ActionEvent Model

**File**: `KeyboardyTests/ModelTests/ActionEventTests.swift`

| Test Case | Setup | Input | Expected Output | Priority |
|-----------|-------|-------|-----------------|----------|
| testActionEventInitialization_Mouse | TrackedApp, ShortcutAction | eventType: .mouse | ActionEvent with timestamp, type .mouse, correct relationships | P0 |
| testActionEventInitialization_Keyboard | TrackedApp, ShortcutAction | eventType: .keyboard | ActionEvent with type .keyboard | P0 |
| testActionEventTimestamp_IsCurrentDate | None | Create ActionEvent | timestamp is approximately Date() | P1 |
| testActionEventPersistence_SaveAndFetch | In-memory ModelContainer | Insert, save, fetch | All properties intact | P0 |
| testActionEventPersistence_FetchByDateRange | 10 events across 3 days | Fetch events for specific day | Returns only events from that day | P1 |
| testActionEventPersistence_FetchByApp | Events for 2 different apps | Fetch events for app A | Returns only app A events | P1 |
| testActionEventPersistence_FetchByType | 5 mouse, 5 keyboard events | Fetch mouse events only | Returns 5 events | P1 |

---

#### Test Suite: UserPreferences Model

**File**: `KeyboardyTests/ModelTests/UserPreferencesTests.swift`

| Test Case | Setup | Input | Expected Output | Priority |
|-----------|-------|-------|-----------------|----------|
| testDefaultPreferences | None | Create UserPreferences() | mouseRateThreshold: 70, minActionCount: 5, cooldownMinutes: 30, hudPosition: .topRight, hudSize: .medium, autoDismissSeconds: 4 | P0 |
| testPreferences_CustomThreshold | None | Set mouseRateThreshold = 85 | Value persisted and readable | P0 |
| testPreferences_ThresholdClamping_TooLow | None | Set mouseRateThreshold = 30 | Clamped to 50 (minimum) | P1 |
| testPreferences_ThresholdClamping_TooHigh | None | Set mouseRateThreshold = 95 | Clamped to 90 (maximum) | P1 |
| testPreferences_MinActionCountClamping | None | Set minActionCount = 1 | Clamped to 3 (minimum) | P1 |
| testPreferences_CooldownRange | None | Set cooldownMinutes = 240 | Value accepted (max 4 hours) | P1 |
| testPreferences_HUDPositionOptions | None | Set each HUDPosition case | All 5 positions work: topRight, topLeft, bottomRight, bottomLeft, center | P1 |
| testPreferences_PersistsAcrossRestart | UserDefaults mock | Write preferences, re-read | Values match what was written | P0 |
| testPreferences_LaunchAtLogin_Default | None | Check launchAtLogin | Defaults to false | P1 |
| testPreferences_ShowMenuBarIcon_Default | None | Check showMenuBarIcon | Defaults to true | P1 |

---

### 3.2 ViewModel Tests

#### Test Suite: ThresholdEngine

**File**: `KeyboardyTests/ViewModelTests/ThresholdEngineTests.swift`

The ThresholdEngine is the core decision logic that determines when to show a HUD. It evaluates three conditions: mouse rate > threshold, action count > minimum, and cooldown elapsed.

| Test Case | Setup | Input | Expected Output | Priority |
|-----------|-------|-------|-----------------|----------|
| testShouldTriggerHUD_AllConditionsMet | mouseRate=80%, count=8, lastHUD=31min ago, threshold=70%, min=5, cooldown=30min | Evaluate | Returns true | P0 |
| testShouldNotTrigger_MouseRateBelowThreshold | mouseRate=60%, count=8, cooldown elapsed | Evaluate | Returns false | P0 |
| testShouldNotTrigger_CountBelowMinimum | mouseRate=80%, count=3, cooldown elapsed | Evaluate | Returns false | P0 |
| testShouldNotTrigger_CooldownNotElapsed | mouseRate=80%, count=8, lastHUD=10min ago, cooldown=30min | Evaluate | Returns false | P0 |
| testShouldNotTrigger_NoConditionsMet | mouseRate=40%, count=2, lastHUD=5min ago | Evaluate | Returns false | P1 |
| testShouldTrigger_ExactThreshold | mouseRate=70%, count=5, lastHUD=30min ago, threshold=70%, min=5, cooldown=30min | Evaluate | Returns true (boundary: >= threshold) | P0 |
| testShouldNotTrigger_JustBelowThreshold | mouseRate=69%, count=5, cooldown elapsed | Evaluate | Returns false | P0 |
| testShouldTrigger_FirstEverHUD | mouseRate=80%, count=8, lastHUD=nil (never shown) | Evaluate | Returns true | P0 |
| testShouldTrigger_CustomThresholds | mouseRate=55%, count=4, cooldown elapsed, threshold=50%, min=3 | Evaluate | Returns true | P1 |
| testShouldNotTrigger_AppDisabled | mouseRate=80%, count=8, cooldown elapsed, app.isEnabled=false | Evaluate | Returns false | P0 |
| testThresholdUpdate_ImmediateEffect | Change threshold from 70% to 90% mid-evaluation | Re-evaluate same action | Different result | P1 |
| testRollingWindow_7Days | Events spread across 10 days | Evaluate with 7-day window | Only counts events from last 7 days | P1 |
| testInactivityReset_30Days | App not used for 31 days | Evaluate | Action counts reset for that app | P2 |

**Implementation Example**:

```swift
import XCTest
@testable import Keyboardy

final class ThresholdEngineTests: XCTestCase {
    var sut: ThresholdEngine!
    var preferences: UserPreferences!

    override func setUp() {
        super.setUp()
        preferences = UserPreferences()  // defaults: threshold=70%, min=5, cooldown=30min
        sut = ThresholdEngine(preferences: preferences)
    }

    override func tearDown() {
        sut = nil
        preferences = nil
        super.tearDown()
    }

    // Test: All three conditions met -- HUD should trigger
    func testShouldTriggerHUD_AllConditionsMet() {
        // Given
        let evaluation = ThresholdEvaluation(
            mouseRate: 80,
            actionCount: 8,
            lastHUDTimestamp: Date().addingTimeInterval(-31 * 60),  // 31 minutes ago
            isAppEnabled: true
        )

        // When
        let result = sut.shouldTriggerHUD(for: evaluation)

        // Then
        XCTAssertTrue(result, "HUD should trigger when all conditions are met")
    }

    // Test: Mouse rate below threshold -- HUD should NOT trigger
    func testShouldNotTrigger_MouseRateBelowThreshold() {
        // Given
        let evaluation = ThresholdEvaluation(
            mouseRate: 60,
            actionCount: 8,
            lastHUDTimestamp: Date().addingTimeInterval(-60 * 60),  // 1 hour ago
            isAppEnabled: true
        )

        // When
        let result = sut.shouldTriggerHUD(for: evaluation)

        // Then
        XCTAssertFalse(result, "HUD should not trigger when mouse rate is below threshold")
    }

    // Test: Cooldown not elapsed -- HUD should NOT trigger
    func testShouldNotTrigger_CooldownNotElapsed() {
        // Given
        let evaluation = ThresholdEvaluation(
            mouseRate: 80,
            actionCount: 8,
            lastHUDTimestamp: Date().addingTimeInterval(-10 * 60),  // 10 minutes ago
            isAppEnabled: true
        )

        // When
        let result = sut.shouldTriggerHUD(for: evaluation)

        // Then
        XCTAssertFalse(result, "HUD should not trigger when cooldown has not elapsed")
    }

    // Test: First-ever HUD (nil lastHUDTimestamp) -- HUD should trigger
    func testShouldTrigger_FirstEverHUD() {
        // Given
        let evaluation = ThresholdEvaluation(
            mouseRate: 80,
            actionCount: 8,
            lastHUDTimestamp: nil,  // Never shown before
            isAppEnabled: true
        )

        // When
        let result = sut.shouldTriggerHUD(for: evaluation)

        // Then
        XCTAssertTrue(result, "HUD should trigger on first-ever evaluation with no prior HUD")
    }

    // Test: Exact boundary values -- threshold is inclusive (>=)
    func testShouldTrigger_ExactThreshold() {
        // Given
        let evaluation = ThresholdEvaluation(
            mouseRate: 70,          // exactly at threshold
            actionCount: 5,         // exactly at minimum
            lastHUDTimestamp: Date().addingTimeInterval(-30 * 60),  // exactly at cooldown
            isAppEnabled: true
        )

        // When
        let result = sut.shouldTriggerHUD(for: evaluation)

        // Then
        XCTAssertTrue(result, "HUD should trigger at exact boundary values (inclusive)")
    }

    // Test: App disabled -- HUD should NOT trigger regardless of other conditions
    func testShouldNotTrigger_AppDisabled() {
        // Given
        let evaluation = ThresholdEvaluation(
            mouseRate: 95,
            actionCount: 50,
            lastHUDTimestamp: Date().addingTimeInterval(-24 * 60 * 60),  // 1 day ago
            isAppEnabled: false
        )

        // When
        let result = sut.shouldTriggerHUD(for: evaluation)

        // Then
        XCTAssertFalse(result, "HUD should never trigger for disabled apps")
    }
}
```

---

#### Test Suite: BehaviorTrackingService

**File**: `KeyboardyTests/ViewModelTests/BehaviorTrackingServiceTests.swift`

| Test Case | Setup | Input | Expected Output | Priority |
|-----------|-------|-------|-----------------|----------|
| testLogMouseEvent_NewAction | Empty store, known ShortcutAction | Mouse click on "Copy" | ActionEvent created with type .mouse, linked to ShortcutAction and TrackedApp | P0 |
| testLogKeyboardEvent_ExistingAction | Existing ShortcutAction with 3 events | Keyboard shortcut for "Copy" | ActionEvent created with type .keyboard, total events = 4 | P0 |
| testLogMouseEvent_UnknownAction | No matching ShortcutAction | Mouse click on unknown action | Event ignored, no crash | P0 |
| testComputeMouseRate_ForAction | 7 mouse, 3 keyboard events | Compute mouse rate for action | Returns 70 | P0 |
| testComputeMouseRate_ForApp | Multiple actions, various rates | Compute aggregate mouse rate for app | Returns weighted average | P1 |
| testComputeEfficiencyScore_Today | 30 keyboard, 70 mouse events today | Compute today's efficiency | Returns 30% | P0 |
| testComputeEfficiencyScore_NoData | No events today | Compute today's efficiency | Returns nil or 0 | P1 |
| testTopActionsToLearn | 10 actions with various mouse rates | Get top 3 by mouse rate | Returns 3 actions with highest mouse rate, sorted descending | P0 |
| testTopActionsToLearn_MinimumThreshold | 10 actions, some below min count | Get top 3 | Excludes actions below minimum action count | P1 |
| testTrendCalculation_Improving | Yesterday 50% efficiency, today 72% | Compute trend | Returns +22 (positive trend) | P1 |
| testTrendCalculation_Declining | Yesterday 80%, today 65% | Compute trend | Returns -15 (negative trend) | P1 |
| testTrendCalculation_NoYesterdayData | No events yesterday | Compute trend | Returns nil | P2 |
| testDebounce_RapidClicks | 5 mouse events within 100ms | Log all | Only 1 event recorded (debounced) | P0 |
| testMenuClickCancel_Escape | Menu opened then Escape pressed | Check event log | No mouse event recorded | P1 |

**Implementation Example**:

```swift
import XCTest
import SwiftData
@testable import Keyboardy

final class BehaviorTrackingServiceTests: SwiftDataTestCase {
    var sut: BehaviorTrackingService!
    var mockAccessibility: MockAccessibilityService!

    override func setUp() {
        super.setUp()
        mockAccessibility = MockAccessibilityService()
        sut = BehaviorTrackingService(
            modelContext: modelContext,
            accessibilityService: mockAccessibility
        )
    }

    override func tearDown() {
        sut = nil
        mockAccessibility = nil
        super.tearDown()
    }

    // Test: Logging a mouse event creates an ActionEvent in SwiftData
    func testLogMouseEvent_NewAction() throws {
        // Given
        let app = TrackedApp(bundleID: "com.apple.Xcode", displayName: "Xcode")
        let shortcut = ShortcutAction(
            actionName: "Copy",
            menuPath: "Edit > Copy",
            shortcutKeyCombo: "C",
            modifierFlags: .command,
            associatedApp: app
        )
        modelContext.insert(app)
        modelContext.insert(shortcut)
        try modelContext.save()

        // When
        sut.logMouseEvent(actionName: "Copy", bundleID: "com.apple.Xcode")

        // Then
        let descriptor = FetchDescriptor<ActionEvent>()
        let events = try modelContext.fetch(descriptor)
        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(events.first?.eventType, .mouse)
        XCTAssertEqual(events.first?.associatedAction?.actionName, "Copy")
    }

    // Test: Today's efficiency score calculation
    func testComputeEfficiencyScore_Today() throws {
        // Given: 30 keyboard events and 70 mouse events
        let app = TrackedApp(bundleID: "com.apple.Xcode", displayName: "Xcode")
        let shortcut = ShortcutAction(
            actionName: "Copy",
            menuPath: "Edit > Copy",
            shortcutKeyCombo: "C",
            modifierFlags: .command,
            associatedApp: app
        )
        modelContext.insert(app)
        modelContext.insert(shortcut)

        for _ in 0..<30 {
            modelContext.insert(ActionEvent(
                timestamp: Date(),
                eventType: .keyboard,
                associatedAction: shortcut,
                associatedApp: app
            ))
        }
        for _ in 0..<70 {
            modelContext.insert(ActionEvent(
                timestamp: Date(),
                eventType: .mouse,
                associatedAction: shortcut,
                associatedApp: app
            ))
        }
        try modelContext.save()

        // When
        let efficiency = sut.computeTodayEfficiency()

        // Then
        XCTAssertEqual(efficiency, 30, "Efficiency should be 30% (30 keyboard / 100 total)")
    }

    // Test: Debounce prevents rapid duplicate events
    func testDebounce_RapidClicks() throws {
        // Given
        let app = TrackedApp(bundleID: "com.apple.Xcode", displayName: "Xcode")
        let shortcut = ShortcutAction(
            actionName: "Copy",
            menuPath: "Edit > Copy",
            shortcutKeyCombo: "C",
            modifierFlags: .command,
            associatedApp: app
        )
        modelContext.insert(app)
        modelContext.insert(shortcut)
        try modelContext.save()

        // When: 5 rapid events within debounce window
        for _ in 0..<5 {
            sut.logMouseEvent(actionName: "Copy", bundleID: "com.apple.Xcode")
        }

        // Then
        let descriptor = FetchDescriptor<ActionEvent>()
        let events = try modelContext.fetch(descriptor)
        XCTAssertEqual(events.count, 1, "Only one event should be recorded due to debounce")
    }
}
```

---

#### Test Suite: ShortcutStore (CRUD Operations)

**File**: `KeyboardyTests/ViewModelTests/ShortcutStoreTests.swift`

| Test Case | Setup | Input | Expected Output | Priority |
|-----------|-------|-------|-----------------|----------|
| testAddDiscoveredShortcuts | Empty store | Array of 5 DiscoveredShortcuts for Xcode | 5 ShortcutActions created, linked to TrackedApp "Xcode" | P0 |
| testAddDiscoveredShortcuts_NewApp | Empty store | Shortcuts for unknown bundleID | TrackedApp auto-created, then shortcuts added | P0 |
| testAddDiscoveredShortcuts_ExistingApp | App with 3 shortcuts | 5 shortcuts (2 new, 3 existing) | 2 new shortcuts added, 3 existing updated, total = 5 | P0 |
| testAddDiscoveredShortcuts_RemovedShortcut | App with 5 shortcuts | Rescan finds only 4 | 1 shortcut marked as removed or soft-deleted | P1 |
| testFetchShortcuts_ForApp | 2 apps with shortcuts | Fetch for app A | Returns only app A shortcuts | P0 |
| testFetchShortcuts_EnabledAppsOnly | 3 apps (1 disabled) | Fetch all enabled | Returns shortcuts for 2 enabled apps only | P1 |
| testFindShortcut_ByKeyCombo | Multiple shortcuts | Find by key "C" + .command for bundleID | Returns matching ShortcutAction | P0 |
| testFindShortcut_NoMatch | Multiple shortcuts | Find by non-existent key combo | Returns nil | P1 |
| testResetDataForApp | App with shortcuts and events | Reset app data | All events deleted, shortcuts optionally kept | P1 |
| testResetAllData | Multiple apps with data | Reset all | All TrackedApps, ShortcutActions, ActionEvents deleted | P1 |
| testGetTrackedApps | 3 tracked apps | Fetch all | Returns 3 TrackedApps sorted by displayName | P0 |
| testGetTrackedApp_ByBundleID | Multiple apps | Fetch by "com.apple.Xcode" | Returns correct app | P0 |
| testGetOrCreateTrackedApp | No app for bundleID | Get or create | Creates new TrackedApp with bundleID | P0 |

---

#### Test Suite: MenuBarViewModel

**File**: `KeyboardyTests/ViewModelTests/MenuBarViewModelTests.swift`

| Test Case | Setup | Input | Expected Output | Priority |
|-----------|-------|-------|-----------------|----------|
| testInitialState | New ViewModel | None | efficiencyScore = nil, trendDirection = nil, topSuggestions = [], isTracking = false | P0 |
| testEfficiencyDisplay_WithData | 72% efficiency, +5% trend | Access properties | efficiencyDisplayString = "72%", trendArrow = "arrow.up", trendValue = "+5%" | P0 |
| testEfficiencyDisplay_NoData | No events | Access properties | efficiencyDisplayString = "--%", trendArrow = nil | P0 |
| testEfficiencyDisplay_Perfect | 100% keyboard | Access properties | efficiencyDisplayString = "100%", shows celebration message | P1 |
| testTopSuggestions_ShowsTop3 | 10 actions with varying mouse rates | Access topSuggestions | Returns 3 actions with highest mouse rate | P0 |
| testTopSuggestions_Empty | No tracked actions | Access topSuggestions | Returns empty array | P1 |
| testRefresh_UpdatesFromStore | Efficiency changes from 60% to 75% | Call refresh() | Properties updated to new values | P0 |
| testMenuBarTitle | 72% efficiency | Access menuBarTitle | Returns "72%" (compact for menu bar) | P1 |
| testMenuBarTitle_NoData | No data | Access menuBarTitle | Returns "--%" | P1 |

---

#### Test Suite: SettingsViewModel

**File**: `KeyboardyTests/ViewModelTests/SettingsViewModelTests.swift`

| Test Case | Setup | Input | Expected Output | Priority |
|-----------|-------|-------|-----------------|----------|
| testInitialState_LoadsPreferences | UserDefaults with saved preferences | Create ViewModel | All properties match saved preferences | P0 |
| testInitialState_DefaultPreferences | Empty UserDefaults | Create ViewModel | All properties match default values | P0 |
| testUpdateThreshold | Default ViewModel | Set mouseRateThreshold = 85 | Value saved to UserDefaults, UserPreferences updated | P0 |
| testUpdateMinActionCount | Default ViewModel | Set minActionCount = 10 | Value saved, validated against 3-20 range | P0 |
| testUpdateCooldown | Default ViewModel | Set cooldownMinutes = 120 | Value saved | P1 |
| testUpdateHUDPosition | Default ViewModel | Set hudPosition = .bottomLeft | Value saved | P1 |
| testUpdateHUDSize | Default ViewModel | Set hudSize = .large | Value saved | P1 |
| testUpdateAutoDismiss | Default ViewModel | Set autoDismissSeconds = 6 | Value saved | P1 |
| testToggleLaunchAtLogin | Default ViewModel | Toggle launchAtLogin | Value toggled and saved | P1 |
| testToggleAppTracking | App with isEnabled = true | Toggle to false | App.isEnabled = false, saved | P0 |
| testToggleAppTracking_DisableAll | 3 apps all enabled | Disable all | Warning message set: "No apps are being tracked" | P1 |
| testResetAppData_SingleApp | App with events | Reset app | Events cleared, confirmation dialog shown first | P1 |
| testResetAllData_Confirmation | Multiple apps with data | Reset all | Confirmation dialog shown, then all data cleared on confirm | P1 |
| testTrackedAppsList | 5 tracked apps | Access trackedApps | Returns sorted list with per-app efficiency scores | P0 |
| testSettingsChange_ImmediateEffect | ViewModel + ThresholdEngine | Change threshold | ThresholdEngine uses new value on next evaluation | P0 |

---

### 3.3 Service Tests

#### Test Suite: AccessibilityService (Integration with Mock)

**File**: `KeyboardyTests/ServiceTests/AccessibilityServiceTests.swift`

Note: The real `AccessibilityService` cannot be unit tested because it requires `AXIsProcessTrusted()`. These tests validate the *pipeline* using the mock.

| Test Case | Setup | Input | Expected Output | Priority |
|-----------|-------|-------|-----------------|----------|
| testPermissionCheck_Trusted | Mock returns true | Call isAccessibilityTrusted() | Returns true | P0 |
| testPermissionCheck_NotTrusted | Mock returns false | Call isAccessibilityTrusted() | Returns false | P0 |
| testScanMenuBar_ReturnsShortcuts | Mock returns 5 shortcuts | Call scanMenuBar(for: "com.apple.Xcode") | Returns 5 DiscoveredShortcuts | P0 |
| testScanMenuBar_EmptyMenuBar | Mock returns empty array | Call scanMenuBar(for: bundleID) | Returns empty array, no error | P1 |
| testScanMenuBar_ThrowsOnFailure | Mock configured to throw | Call scanMenuBar | Throws AccessibilityError.scanFailed | P0 |
| testScanMenuBar_IncrementsScanCount | Mock | Call scanMenuBar twice | scanCallCount = 2 | P2 |

---

## 4. Integration Test Cases

### 4.1 AccessibilityService + ShortcutStore Pipeline

**File**: `KeyboardyTests/IntegrationTests/ShortcutDiscoveryIntegrationTests.swift`

Tests the flow: App activates -> Accessibility scans menu bar -> Shortcuts stored in SwiftData.

| Test Case | Setup | Action | Expected Result | Priority |
|-----------|-------|--------|-----------------|----------|
| testAppActivation_TriggersRescan | MockAccessibility with shortcuts, empty store | Simulate app activation for Xcode | ShortcutStore contains discovered shortcuts for Xcode, TrackedApp created | P0 |
| testAppActivation_UpdatesExistingShortcuts | Store has 3 shortcuts for Xcode, mock returns 5 | Simulate Xcode activation | Store updated to 5 shortcuts, existing shortcuts preserved with updated data | P0 |
| testAppActivation_DisabledApp | Store has Xcode with isEnabled=false | Simulate Xcode activation | No scan performed (skip disabled apps) | P1 |
| testAppActivation_NoAccessibilityPermission | Mock isAccessibilityTrusted=false | Simulate any app activation | No scan, error state set for user notification | P0 |
| testAppActivation_ScanFailure | Mock throws on scan | Simulate app activation | Error handled gracefully, store unchanged, logged | P1 |
| testAppActivation_MenuBarlessApp | Mock returns empty for this bundleID | Simulate activation of menu-bar-less app | TrackedApp created but with no shortcuts, flagged as "no menu bar" | P1 |
| testConcurrentScans | Two apps activate rapidly | Simulate rapid sequential activations | Both scanned correctly, no data corruption | P1 |

**Implementation Example**:

```swift
import XCTest
import SwiftData
@testable import Keyboardy

final class ShortcutDiscoveryIntegrationTests: SwiftDataTestCase {
    var shortcutStore: ShortcutStore!
    var mockAccessibility: MockAccessibilityService!
    var discoveryCoordinator: ShortcutDiscoveryCoordinator!

    override func setUp() {
        super.setUp()
        mockAccessibility = MockAccessibilityService()
        shortcutStore = ShortcutStore(modelContext: modelContext)
        discoveryCoordinator = ShortcutDiscoveryCoordinator(
            accessibilityService: mockAccessibility,
            shortcutStore: shortcutStore
        )
    }

    override func tearDown() {
        discoveryCoordinator = nil
        shortcutStore = nil
        mockAccessibility = nil
        super.tearDown()
    }

    // Test: Full pipeline from app activation to shortcuts stored
    func testAppActivation_TriggersRescan() async throws {
        // Given
        mockAccessibility.shortcutsToReturn["com.apple.Xcode"] = [
            DiscoveredShortcut(
                actionName: "Copy",
                menuPath: "Edit > Copy",
                keyEquivalent: "c",
                modifierFlags: .command
            ),
            DiscoveredShortcut(
                actionName: "Paste",
                menuPath: "Edit > Paste",
                keyEquivalent: "v",
                modifierFlags: .command
            ),
            DiscoveredShortcut(
                actionName: "Find and Replace",
                menuPath: "Edit > Find > Find and Replace",
                keyEquivalent: "h",
                modifierFlags: [.command, .shift]
            )
        ]

        // When
        await discoveryCoordinator.handleAppActivation(bundleID: "com.apple.Xcode")

        // Then
        let apps = try modelContext.fetch(FetchDescriptor<TrackedApp>())
        XCTAssertEqual(apps.count, 1)
        XCTAssertEqual(apps.first?.bundleID, "com.apple.Xcode")

        let shortcuts = try modelContext.fetch(FetchDescriptor<ShortcutAction>())
        XCTAssertEqual(shortcuts.count, 3)

        let copyAction = shortcuts.first { $0.actionName == "Copy" }
        XCTAssertNotNil(copyAction)
        XCTAssertEqual(copyAction?.shortcutKeyCombo, "c")
    }
}
```

---

### 4.2 EventMonitor + BehaviorTracker Pipeline

**File**: `KeyboardyTests/IntegrationTests/BehaviorTrackingIntegrationTests.swift`

Tests the flow: User clicks menu item -> EventMonitor detects click -> BehaviorTracker logs event -> SwiftData updated.

| Test Case | Setup | Action | Expected Result | Priority |
|-----------|-------|--------|-----------------|----------|
| testMenuClick_LogsMouseEvent | TrackedApp with shortcuts in store | Simulate menu click on "Copy" via MockEventMonitor | ActionEvent created with type .mouse for "Copy" | P0 |
| testKeyboardShortcut_LogsKeyboardEvent | TrackedApp with shortcuts in store | Simulate Cmd+C press via MockEventMonitor | ActionEvent created with type .keyboard for "Copy" | P0 |
| testMixedInput_UpdatesMouseRate | 7 menu clicks + 3 keyboard shortcuts for same action | Simulate mixed inputs | ShortcutAction.mouseRate = 70 | P0 |
| testFullLearningCycle | Start at 100% mouse rate | Simulate decreasing mouse usage over time | Mouse rate decreases, eventually drops below threshold | P0 |
| testMenuClick_UnknownAction | No matching ShortcutAction | Simulate menu click on unknown action | Event ignored, no crash, optionally triggers rescan | P1 |
| testEventLogging_AcrossMultipleApps | 2 apps with shortcuts | Simulate events for both apps | Events correctly attributed to each app | P1 |
| testEventLogging_Persistence | Log several events | Destroy service, recreate, fetch events | All events persisted and retrievable | P0 |

**Implementation Example**:

```swift
import XCTest
import SwiftData
@testable import Keyboardy

final class BehaviorTrackingIntegrationTests: SwiftDataTestCase {
    var mockEventMonitor: MockEventMonitor!
    var behaviorTracker: BehaviorTrackingService!
    var shortcutStore: ShortcutStore!

    override func setUp() {
        super.setUp()
        mockEventMonitor = MockEventMonitor()
        shortcutStore = ShortcutStore(modelContext: modelContext)
        behaviorTracker = BehaviorTrackingService(
            modelContext: modelContext,
            accessibilityService: MockAccessibilityService()
        )
        mockEventMonitor.delegate = behaviorTracker
    }

    override func tearDown() {
        mockEventMonitor = nil
        behaviorTracker = nil
        shortcutStore = nil
        super.tearDown()
    }

    // Test: Full learning cycle from 100% mouse to below threshold
    func testFullLearningCycle() throws {
        // Given: Set up app and shortcut
        let app = TrackedApp(bundleID: "com.apple.Xcode", displayName: "Xcode")
        let shortcut = ShortcutAction(
            actionName: "Find and Replace",
            menuPath: "Edit > Find and Replace",
            shortcutKeyCombo: "h",
            modifierFlags: [.command, .shift],
            associatedApp: app
        )
        modelContext.insert(app)
        modelContext.insert(shortcut)
        try modelContext.save()

        // Phase 1: User clicks menu 10 times (100% mouse)
        for _ in 0..<10 {
            mockEventMonitor.simulateMenuClick(
                actionName: "Find and Replace",
                bundleID: "com.apple.Xcode"
            )
        }

        var mouseRate = shortcut.mouseRate
        XCTAssertEqual(mouseRate, 100, "Initially should be 100% mouse")

        // Phase 2: User starts using keyboard (mixed)
        for _ in 0..<5 {
            mockEventMonitor.simulateKeyboardShortcut(
                keyEquivalent: "h",
                modifiers: [.command, .shift],
                bundleID: "com.apple.Xcode"
            )
        }

        mouseRate = shortcut.mouseRate
        // 10 mouse / 15 total = 66.7%
        XCTAssertLessThan(mouseRate, 70, "Mouse rate should drop below 70% threshold")

        // Phase 3: User predominantly uses keyboard
        for _ in 0..<10 {
            mockEventMonitor.simulateKeyboardShortcut(
                keyEquivalent: "h",
                modifiers: [.command, .shift],
                bundleID: "com.apple.Xcode"
            )
        }

        mouseRate = shortcut.mouseRate
        // 10 mouse / 25 total = 40%
        XCTAssertEqual(mouseRate, 40, "Mouse rate should be 40% after learning")
    }
}
```

---

### 4.3 ThresholdEngine + HUDPresenter Trigger Chain

**File**: `KeyboardyTests/IntegrationTests/HUDTriggerIntegrationTests.swift`

Tests the flow: BehaviorTracker updates data -> ThresholdEngine evaluates -> HUDPresenter shows/suppresses HUD.

| Test Case | Setup | Action | Expected Result | Priority |
|-----------|-------|--------|-----------------|----------|
| testHUDTriggered_WhenThresholdMet | Action with 80% mouse rate, 8 count, cooldown elapsed | Evaluate and present | MockHUDPresenter.showHUD called with correct HUDContent | P0 |
| testHUDSuppressed_WhenBelowThreshold | Action with 60% mouse rate | Evaluate | MockHUDPresenter.showHUD NOT called | P0 |
| testHUDSuppressed_DuringCooldown | Action with 80% rate, HUD shown 5 min ago | Evaluate | showHUD NOT called | P0 |
| testHUDContent_Correctness | Action "Find and Replace", 80% mouse rate, Cmd+Shift+H | Trigger HUD | HUDContent has actionName="Find and Replace", shortcutDisplay="Cmd+Shift+H", mouseRatePercentage=80 | P0 |
| testHUDQueue_MultipleTriggersSimultaneous | 3 actions all eligible | Evaluate all simultaneously | Only 1 HUD shown, others queued | P1 |
| testHUDSuppression_FullScreen | Action eligible, but app is fullscreen | Evaluate | HUD suppressed | P1 |
| testHUDSuppression_UserTyping | Action eligible, but user is actively typing | Evaluate | HUD suppressed | P1 |
| testHUD_UpdatesLastTimestamp | HUD successfully shown | Check lastHUDTimestamp for action | Timestamp updated to now | P0 |
| testEndToEnd_MenuClickToHUD | Empty store, then simulate enough menu clicks to trigger | Full pipeline simulation | After N clicks, HUD finally triggers with correct content | P0 |

**Implementation Example**:

```swift
import XCTest
import SwiftData
@testable import Keyboardy

final class HUDTriggerIntegrationTests: SwiftDataTestCase {
    var thresholdEngine: ThresholdEngine!
    var mockHUDPresenter: MockHUDPresenter!
    var hudCoordinator: HUDCoordinator!
    var preferences: UserPreferences!

    override func setUp() {
        super.setUp()
        preferences = UserPreferences()
        thresholdEngine = ThresholdEngine(preferences: preferences)
        mockHUDPresenter = MockHUDPresenter()
        hudCoordinator = HUDCoordinator(
            thresholdEngine: thresholdEngine,
            hudPresenter: mockHUDPresenter,
            modelContext: modelContext
        )
    }

    override func tearDown() {
        hudCoordinator = nil
        mockHUDPresenter = nil
        thresholdEngine = nil
        preferences = nil
        super.tearDown()
    }

    // Test: End-to-end -- menu clicks accumulate until HUD triggers
    func testEndToEnd_MenuClickToHUD() throws {
        // Given
        let app = TrackedApp(bundleID: "com.apple.Xcode", displayName: "Xcode")
        let shortcut = ShortcutAction(
            actionName: "Find and Replace",
            menuPath: "Edit > Find and Replace",
            shortcutKeyCombo: "H",
            modifierFlags: [.command, .shift],
            associatedApp: app
        )
        modelContext.insert(app)
        modelContext.insert(shortcut)

        // Simulate 4 mouse events (below minimum count of 5)
        for _ in 0..<4 {
            let event = ActionEvent(
                timestamp: Date(),
                eventType: .mouse,
                associatedAction: shortcut,
                associatedApp: app
            )
            modelContext.insert(event)
        }
        try modelContext.save()

        // When: Evaluate after 4 events
        hudCoordinator.evaluateAndPresent(for: shortcut, in: app)

        // Then: HUD should NOT show (below minimum count)
        XCTAssertEqual(mockHUDPresenter.showCallCount, 0)

        // When: Add 5th event (now meets all conditions)
        let fifthEvent = ActionEvent(
            timestamp: Date(),
            eventType: .mouse,
            associatedAction: shortcut,
            associatedApp: app
        )
        modelContext.insert(fifthEvent)
        try modelContext.save()

        hudCoordinator.evaluateAndPresent(for: shortcut, in: app)

        // Then: HUD should show
        XCTAssertEqual(mockHUDPresenter.showCallCount, 1)
        XCTAssertEqual(mockHUDPresenter.lastShownContent?.actionName, "Find and Replace")
        XCTAssertEqual(mockHUDPresenter.lastShownContent?.shortcutDisplay, "Cmd+Shift+H")
        XCTAssertEqual(mockHUDPresenter.lastShownContent?.mouseRatePercentage, 100)
    }
}
```

---

### 4.4 Data Persistence Integration

**File**: `KeyboardyTests/IntegrationTests/DataPersistenceIntegrationTests.swift`

| Test Case | Setup | Action | Expected Result | Priority |
|-----------|-------|--------|-----------------|----------|
| testSaveAndFetchTrackedApp | Empty in-memory store | Create TrackedApp, save, fetch | App retrieved with all properties | P0 |
| testSaveAndFetchShortcutWithRelationships | TrackedApp exists | Create ShortcutAction linked to app, save, fetch | Shortcut retrieved, associatedApp relationship intact | P0 |
| testSaveAndFetchEventChain | App + Shortcut exist | Create ActionEvent linked to both, save, fetch | Event retrieved with all relationships intact | P0 |
| testCascadeDelete_AppToShortcuts | App with 5 shortcuts | Delete app | All 5 shortcuts deleted | P0 |
| testCascadeDelete_AppToEvents | App with shortcuts and events | Delete app | All shortcuts AND events deleted | P0 |
| testFetchByPredicate_DateRange | 20 events across 7 days | Fetch events for today only | Returns only today's events | P1 |
| testFetchByPredicate_EventType | 10 mouse + 10 keyboard events | Fetch mouse events only | Returns 10 events | P1 |
| testFetchByPredicate_AppSpecific | Events for 3 apps | Fetch for "com.apple.Xcode" | Returns only Xcode events | P1 |
| testBulkInsert_Performance | None | Insert 1000 events | Completes without error, data retrievable | P2 |
| testConcurrentAccess | Two ModelContexts | Both write simultaneously | No data corruption | P2 |

---

## 5. UI Test Cases

### 5.1 Constraints and Approach

Keyboardy's UI has three primary surfaces:
1. **Settings Window** (SwiftUI) -- testable via XCUITest
2. **Menu Bar Dropdown** (NSMenu/SwiftUI) -- partially testable via XCUITest
3. **HUD Panel** (NSPanel) -- NOT testable via XCUITest; manual only

For XCUITest, the app must be launched with special arguments to bypass Accessibility permission checks and use mock data.

### 5.2 Critical User Journey 1: Onboarding & Permission Grant

**Priority**: P0
**Type**: Manual (requires real System Settings interaction)
**Estimated Duration**: 3 minutes

| Step | User Action | Expected UI State | Assertions | Priority |
|------|-------------|-------------------|------------|----------|
| 1 | Launch app for first time | Welcome screen shown in window | "Your keyboard coach" tagline visible, "Get Started" button exists | P0 |
| 2 | Click "Get Started" | Accessibility permission screen shown | Explanation text visible, "Open System Settings" button exists, "I've Already Granted Access" button exists | P0 |
| 3 | Click "Open System Settings" | System Settings > Privacy & Security > Accessibility opens | Keyboardy visible in the app list | P0 |
| 4 | Toggle Keyboardy ON in System Settings | Permission granted | Return to Keyboardy window | P0 |
| 5 | Click "I've Already Granted Access" | Permission verified screen shown | "You're all set!" message visible | P0 |
| 6 | Click "Start Using Keyboardy" | Onboarding window closes | Menu bar icon appears with "--%" | P0 |
| 7 | Verify menu bar icon | Menu bar shows Keyboardy icon | Icon is visible on primary display | P0 |

**Automated Subset** (uses mock AccessibilityService):

```swift
import XCTest

final class OnboardingUITests: XCTestCase {
    let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchArguments = [
            "--uitesting",
            "--reset-onboarding",
            "--mock-accessibility-trusted"  // Skip real permission check
        ]
        app.launch()
    }

    func testOnboardingFlow_HappyPath() throws {
        // Step 1: Welcome screen
        let welcomeText = app.staticTexts["Your keyboard coach"]
        XCTAssertTrue(welcomeText.waitForExistence(timeout: 3))

        let getStartedButton = app.buttons["Get Started"]
        XCTAssertTrue(getStartedButton.exists)

        // Step 2: Navigate to permission screen
        getStartedButton.click()

        let permissionExplanation = app.staticTexts["Keyboardy needs Accessibility access"]
        XCTAssertTrue(permissionExplanation.waitForExistence(timeout: 2))

        // Step 3: Simulate "already granted" (since we mocked it)
        let alreadyGrantedButton = app.buttons["I've Already Granted Access"]
        XCTAssertTrue(alreadyGrantedButton.exists)
        alreadyGrantedButton.click()

        // Step 4: Verify success screen
        let successText = app.staticTexts["You're all set!"]
        XCTAssertTrue(successText.waitForExistence(timeout: 2))

        // Step 5: Complete onboarding
        let startButton = app.buttons["Start Using Keyboardy"]
        XCTAssertTrue(startButton.exists)
        startButton.click()

        // Step 6: Verify onboarding window closed
        // (Window should no longer be present)
        XCTAssertFalse(welcomeText.waitForExistence(timeout: 2))
    }

    func testOnboardingFlow_PermissionNotGranted() throws {
        // Override to mock permission as NOT trusted
        app.terminate()
        app.launchArguments = [
            "--uitesting",
            "--reset-onboarding",
            "--mock-accessibility-not-trusted"
        ]
        app.launch()

        // Navigate to permission screen
        app.buttons["Get Started"].click()

        // Click "I've Already Granted Access" without actually granting
        let alreadyGrantedButton = app.buttons["I've Already Granted Access"]
        alreadyGrantedButton.click()

        // Should show error/retry state
        let retryMessage = app.staticTexts["Accessibility access not detected"]
        XCTAssertTrue(retryMessage.waitForExistence(timeout: 2))

        // "Open System Settings" button should still be available
        let openSettingsButton = app.buttons["Open System Settings"]
        XCTAssertTrue(openSettingsButton.exists)
    }
}
```

---

### 5.3 Critical User Journey 2: Settings Window

**Priority**: P0
**Type**: Automated (XCUITest)
**Estimated Duration**: 15 seconds

| Step | User Action | Expected UI State | Assertions | Priority |
|------|-------------|-------------------|------------|----------|
| 1 | Open Settings (via menu bar > Settings) | Settings window opens | Window title is "Settings" or "Keyboardy Settings", tabbed interface visible | P0 |
| 2 | Verify General tab | General tab active by default | Launch at login toggle, Show menu bar icon toggle, HUD position picker, HUD size picker, Auto-dismiss slider visible | P0 |
| 3 | Toggle "Launch at Login" | Toggle changes state | Toggle reflects new value | P0 |
| 4 | Change HUD position to "Bottom Left" | Picker updates | Selected value = "Bottom Left" | P1 |
| 5 | Switch to Thresholds tab | Thresholds tab shown | Mouse rate slider, min action count stepper, cooldown dropdown visible | P0 |
| 6 | Adjust mouse rate slider to 80% | Slider moves | Value label shows "80%" | P0 |
| 7 | Increment min action count | Stepper increments | Value shows new number (e.g., 6) | P1 |
| 8 | Switch to Apps tab | Apps tab shown | List of tracked apps with toggles and efficiency scores | P0 |
| 9 | Toggle an app off | App's toggle changes | App shows as disabled | P0 |
| 10 | Close Settings | Window closes | Settings saved automatically | P0 |

**Implementation**:

```swift
import XCTest

final class SettingsUITests: XCTestCase {
    let app = XCUIApplication()

    override func setUpWithError() throws {
        continueAfterFailure = false
        app.launchArguments = [
            "--uitesting",
            "--skip-onboarding",
            "--mock-accessibility-trusted",
            "--seed-test-data"  // Pre-populate with sample tracked apps
        ]
        app.launch()
    }

    func testSettingsWindow_GeneralTab() throws {
        // Open Settings
        openSettings()

        // Verify General tab (should be default)
        let generalTab = app.buttons["General"]
        XCTAssertTrue(generalTab.waitForExistence(timeout: 3))

        // Verify key controls exist
        let launchToggle = app.switches["Launch at Login"]
        XCTAssertTrue(launchToggle.exists)

        let menuBarToggle = app.switches["Show Menu Bar Icon"]
        XCTAssertTrue(menuBarToggle.exists)

        // Toggle Launch at Login
        let initialValue = launchToggle.value as? String
        launchToggle.click()
        let newValue = launchToggle.value as? String
        XCTAssertNotEqual(initialValue, newValue, "Toggle should change state")
    }

    func testSettingsWindow_ThresholdsTab() throws {
        openSettings()

        // Switch to Thresholds tab
        let thresholdsTab = app.buttons["Thresholds"]
        XCTAssertTrue(thresholdsTab.exists)
        thresholdsTab.click()

        // Verify threshold controls exist
        let mouseRateSlider = app.sliders["Mouse Rate Threshold"]
        XCTAssertTrue(mouseRateSlider.waitForExistence(timeout: 2))

        let cooldownPicker = app.popUpButtons["Cooldown Period"]
        XCTAssertTrue(cooldownPicker.exists)
    }

    func testSettingsWindow_AppsTab() throws {
        openSettings()

        // Switch to Apps tab
        let appsTab = app.buttons["Apps"]
        XCTAssertTrue(appsTab.exists)
        appsTab.click()

        // Verify app list is shown
        let appList = app.tables.firstMatch
        XCTAssertTrue(appList.waitForExistence(timeout: 2))

        // At least one tracked app should be present (from seed data)
        XCTAssertGreaterThan(appList.cells.count, 0, "Should have at least one tracked app")
    }

    // MARK: - Helpers

    private func openSettings() {
        // Click the menu bar icon to open dropdown, then click Settings
        let menuBarItem = app.statusItems.firstMatch
        if menuBarItem.waitForExistence(timeout: 3) {
            menuBarItem.click()
            let settingsMenuItem = app.menuItems["Settings..."]
            if settingsMenuItem.waitForExistence(timeout: 2) {
                settingsMenuItem.click()
            }
        }
    }
}
```

---

### 5.4 Critical User Journey 3: Menu Bar Dropdown

**Priority**: P1
**Type**: Automated (XCUITest, partial)
**Estimated Duration**: 10 seconds

| Step | User Action | Expected UI State | Assertions | Priority |
|------|-------------|-------------------|------------|----------|
| 1 | Click menu bar icon | Dropdown opens | Efficiency score visible, trend visible | P0 |
| 2 | Verify efficiency display | Shows percentage or "--%" | Correct format | P0 |
| 3 | Verify top suggestions | Shows up to 3 shortcuts to learn | Action name, shortcut, mouse rate for each | P1 |
| 4 | Click "Settings..." | Settings window opens | Window appears | P0 |
| 5 | Click menu bar icon again | Dropdown opens | Same state | P1 |
| 6 | Click "Quit Keyboardy" | App quits | App no longer running | P0 |

---

### 5.5 Manual-Only Test Cases: HUD Appearance

**Priority**: P0
**Type**: Manual
**Reason**: NSPanel HUD is not accessible via XCUITest

| Test Case | Setup | Action | Expected Result | Priority |
|-----------|-------|--------|-----------------|----------|
| testHUD_VisualAppearance | Trigger conditions met | Cause a menu click that triggers HUD | Glassmorphic HUD appears, shows action name, shortcut, mouse rate | P0 |
| testHUD_Position_TopRight | Settings: HUD position = top-right | Trigger HUD | HUD appears in top-right corner of active screen | P0 |
| testHUD_Position_BottomLeft | Settings: HUD position = bottom-left | Trigger HUD | HUD appears in bottom-left corner | P1 |
| testHUD_Position_Center | Settings: HUD position = center | Trigger HUD | HUD appears centered | P1 |
| testHUD_AutoDismiss_4s | Settings: auto-dismiss = 4s | Trigger HUD, wait | HUD disappears after ~4 seconds | P0 |
| testHUD_AutoDismiss_Custom | Settings: auto-dismiss = 8s | Trigger HUD, wait | HUD disappears after ~8 seconds | P1 |
| testHUD_ManualDismiss_Escape | HUD visible | Press Escape | HUD dismisses immediately | P0 |
| testHUD_ManualDismiss_Click | HUD visible | Click dismiss button on HUD | HUD dismisses immediately | P0 |
| testHUD_DarkMode | System dark mode enabled | Trigger HUD | HUD uses dark appearance, readable text | P0 |
| testHUD_LightMode | System light mode enabled | Trigger HUD | HUD uses light appearance, readable text | P0 |
| testHUD_FullscreenSuppression | Active app is fullscreen | Trigger conditions met | HUD does NOT appear | P0 |
| testHUD_MultipleDisplays | 2 displays connected | Trigger HUD | HUD appears on the display with the active app | P1 |
| testHUD_Size_Small | Settings: HUD size = small | Trigger HUD | HUD is smaller than default | P1 |
| testHUD_Size_Large | Settings: HUD size = large | Trigger HUD | HUD is larger than default | P1 |
| testHUD_ReducedMotion | System reduced motion enabled | Trigger HUD | HUD fades in (no slide animation) | P1 |
| testHUD_OverlapsInputArea | Text cursor near HUD position | Trigger HUD | HUD repositions to avoid overlap | P2 |
| testHUD_MultipleQueued | 3 actions all eligible | Rapid triggers | HUDs shown one at a time with spacing, not stacked | P1 |

---

## 6. Performance Testing

### 6.1 Performance Targets (from PRD)

| Metric | Target | Measurement Method | Priority |
|--------|--------|-------------------|----------|
| Background CPU (idle) | < 2% average | XCTMetric + Activity Monitor | P0 |
| Background CPU (active scanning) | < 5% peak | XCTMetric + Instruments | P0 |
| Memory usage (resident) | < 50MB | XCTMemoryMetric + Activity Monitor | P0 |
| Memory usage (peak) | < 100MB | Instruments (Allocations) | P1 |
| HUD appearance latency | < 200ms from trigger to visible | XCTClockMetric | P0 |
| Menu bar scan time | < 500ms per application | XCTClockMetric | P0 |
| App launch time (cold) | < 1 second | XCTApplicationLaunchMetric | P0 |
| Battery impact | < 1% per 8-hour workday | Instruments (Energy) | P1 |
| Data storage | < 50MB for 6 months of data | Filesystem check | P2 |

### 6.2 Automated Performance Tests

**File**: `KeyboardyTests/PerformanceTests/PerformanceTests.swift`

```swift
import XCTest
@testable import Keyboardy

final class PerformanceTests: XCTestCase {

    // Test: App launch time
    func testLaunchPerformance() throws {
        if #available(macOS 14.0, *) {
            let app = XCUIApplication()
            app.launchArguments = ["--uitesting", "--skip-onboarding", "--mock-accessibility-trusted"]

            measure(metrics: [XCTApplicationLaunchMetric()]) {
                app.launch()
                app.terminate()
            }
        }
    }

    // Test: Menu bar scan time for a single application
    func testMenuBarScanPerformance() async throws {
        let mockAccessibility = MockAccessibilityService()
        // Simulate a realistic menu bar with 80 shortcuts (typical for an IDE)
        mockAccessibility.shortcutsToReturn["com.apple.Xcode"] = (0..<80).map { i in
            DiscoveredShortcut(
                actionName: "Action \(i)",
                menuPath: "Menu > Submenu > Action \(i)",
                keyEquivalent: String(UnicodeScalar(65 + (i % 26))!),
                modifierFlags: .command
            )
        }

        let shortcutStore = ShortcutStore(modelContext: try TestModelContainer.create().mainContext)
        let coordinator = ShortcutDiscoveryCoordinator(
            accessibilityService: mockAccessibility,
            shortcutStore: shortcutStore
        )

        measure {
            let expectation = expectation(description: "scan")
            Task {
                await coordinator.handleAppActivation(bundleID: "com.apple.Xcode")
                expectation.fulfill()
            }
            wait(for: [expectation], timeout: 5.0)
        }
        // Baseline: < 500ms per scan
    }

    // Test: ThresholdEngine evaluation performance with many actions
    func testThresholdEvaluationPerformance() {
        let preferences = UserPreferences()
        let engine = ThresholdEngine(preferences: preferences)

        // Generate 500 evaluation candidates
        let evaluations = (0..<500).map { _ in
            ThresholdEvaluation(
                mouseRate: Int.random(in: 0...100),
                actionCount: Int.random(in: 0...50),
                lastHUDTimestamp: Bool.random() ? Date().addingTimeInterval(-Double.random(in: 0...7200)) : nil,
                isAppEnabled: true
            )
        }

        measure {
            for evaluation in evaluations {
                _ = engine.shouldTriggerHUD(for: evaluation)
            }
        }
        // Baseline: < 1ms for 500 evaluations
    }

    // Test: HUD content construction latency
    func testHUDContentConstructionPerformance() {
        measure(metrics: [XCTClockMetric()]) {
            for _ in 0..<100 {
                _ = HUDContent(
                    actionName: "Find and Replace",
                    shortcutDisplay: "Cmd+Shift+H",
                    mouseRatePercentage: 80,
                    appName: "Xcode"
                )
            }
        }
    }

    // Test: SwiftData query performance with large dataset
    func testSwiftDataQueryPerformance_LargeDataset() throws {
        let container = try TestModelContainer.create()
        let context = ModelContext(container)

        // Insert 1000 events across 10 apps
        for appIndex in 0..<10 {
            let app = TrackedApp(bundleID: "com.test.app\(appIndex)", displayName: "App \(appIndex)")
            context.insert(app)

            let shortcut = ShortcutAction(
                actionName: "Action",
                menuPath: "Menu > Action",
                shortcutKeyCombo: "A",
                modifierFlags: .command,
                associatedApp: app
            )
            context.insert(shortcut)

            for _ in 0..<100 {
                let event = ActionEvent(
                    timestamp: Date().addingTimeInterval(-Double.random(in: 0...604800)),
                    eventType: Bool.random() ? .mouse : .keyboard,
                    associatedAction: shortcut,
                    associatedApp: app
                )
                context.insert(event)
            }
        }
        try context.save()

        measure {
            // Query: fetch today's events for a specific app
            let today = Calendar.current.startOfDay(for: Date())
            let descriptor = FetchDescriptor<ActionEvent>(
                predicate: #Predicate { $0.timestamp >= today }
            )
            _ = try? context.fetch(descriptor)
        }
    }

    // Test: Memory footprint under sustained use simulation
    func testMemoryFootprint_SustainedUse() throws {
        measure(metrics: [XCTMemoryMetric()]) {
            let container = try! TestModelContainer.create()
            let context = ModelContext(container)

            // Simulate 8 hours of moderate use (200 events)
            let app = TrackedApp(bundleID: "com.test.sustained", displayName: "Test App")
            context.insert(app)

            let shortcut = ShortcutAction(
                actionName: "Copy",
                menuPath: "Edit > Copy",
                shortcutKeyCombo: "C",
                modifierFlags: .command,
                associatedApp: app
            )
            context.insert(shortcut)

            for i in 0..<200 {
                let event = ActionEvent(
                    timestamp: Date().addingTimeInterval(-Double(i * 144)),  // spread over 8 hours
                    eventType: Bool.random() ? .mouse : .keyboard,
                    associatedAction: shortcut,
                    associatedApp: app
                )
                context.insert(event)
            }
            try? context.save()
        }
    }
}
```

### 6.3 Manual Performance Validation

| Test Case | Method | Measurement | Target | Priority |
|-----------|--------|-------------|--------|----------|
| testBackgroundCPU_Idle | Activity Monitor with Keyboardy running for 1 hour, no app switching | Average CPU % | < 2% | P0 |
| testBackgroundCPU_ActiveUse | Activity Monitor while actively using apps for 30 minutes | Average CPU % | < 5% peak | P0 |
| testMemory_Idle | Activity Monitor after 4 hours idle | Real Memory | < 50MB | P0 |
| testMemory_Active | Activity Monitor during active scanning | Real Memory | < 100MB peak | P1 |
| testBattery_8HourSession | Check battery drain over 8-hour workday with Keyboardy vs. without | Battery % difference | < 1% | P1 |
| testDataStorage_6Months | Simulate 6 months of data (insert events spanning 180 days) | SQLite file size | < 50MB | P2 |

---

## 7. Accessibility Testing

### 7.1 VoiceOver Testing

**Manual Test Cases**:

| Screen | Element | Expected VoiceOver Label | Expected Behavior | Priority |
|--------|---------|-------------------------|-------------------|----------|
| Onboarding | "Get Started" button | "Get Started, button" | Announces label, pressing activates | P0 |
| Onboarding | "Open System Settings" button | "Open System Settings, button" | Announces label, pressing opens System Settings | P0 |
| Settings > General | Launch at Login toggle | "Launch at Login, toggle switch, [on/off]" | Announces state, toggle changes on activate | P0 |
| Settings > General | HUD Position picker | "HUD Position, popup button, [current value]" | Announces options when opened | P0 |
| Settings > General | Auto-dismiss slider | "Auto-dismiss duration, [N] seconds, slider" | Announces value, adjustable with arrow keys | P1 |
| Settings > Thresholds | Mouse Rate slider | "Mouse rate threshold, [N] percent, slider" | Announces value, adjustable with arrow keys | P0 |
| Settings > Thresholds | Min Action Count stepper | "Minimum action count, [N], stepper" | Announces value, increment/decrement with arrows | P1 |
| Settings > Thresholds | Cooldown dropdown | "Cooldown period, popup button, [current value]" | Announces options | P1 |
| Settings > Apps | App toggle | "[App Name], tracking [enabled/disabled], toggle switch" | Announces app name and state | P0 |
| Settings > Apps | App efficiency score | "[App Name], [N] percent keyboard efficiency" | Read-only, announces value | P1 |
| Settings > Apps | Reset Data button | "Reset data for [App Name], button" | Announces action | P1 |
| Menu Bar | Menu bar icon | "Keyboardy, [N]% keyboard efficiency" | Announces current score | P0 |
| Menu Dropdown | Efficiency score | "Today: [N]% efficiency, [trend direction] [amount]" | Announces full context | P0 |
| Menu Dropdown | Shortcut suggestion | "[Action Name], try [Shortcut], [N]% mouse rate" | Announces all parts | P1 |
| Menu Dropdown | Settings menu item | "Settings, menu item" | Announces, activates on press | P0 |
| Menu Dropdown | Quit menu item | "Quit Keyboardy, menu item" | Announces, activates on press | P0 |
| HUD Panel | Action name | "[Action Name]" | VoiceOver announces if HUD has accessibility role | P1 |
| HUD Panel | Shortcut display | "Try [Shortcut]" | VoiceOver announces shortcut | P1 |
| HUD Panel | Dismiss button | "Dismiss, button" | Announces, activates on press | P1 |

### 7.2 Keyboard Navigation Testing

| Screen | Navigation | Expected Behavior | Priority |
|--------|-----------|-------------------|----------|
| Settings Window | Tab key | Cycles through all interactive controls in logical order | P0 |
| Settings Window | Shift+Tab | Reverse tab order | P0 |
| Settings Window | Ctrl+Tab | Switches between Settings tabs (General, Thresholds, Apps) | P0 |
| Settings Toggles | Space key | Toggles the focused switch on/off | P0 |
| Settings Sliders | Arrow keys | Adjusts slider value | P0 |
| Settings Steppers | Arrow keys | Increments/decrements stepper value | P0 |
| Settings Dropdowns | Return/Space | Opens dropdown | P0 |
| Menu Dropdown | Arrow keys | Navigates between menu items | P0 |
| Menu Dropdown | Return | Activates selected menu item | P0 |
| Menu Dropdown | Escape | Closes dropdown | P0 |
| HUD Panel | Escape | Dismisses HUD | P0 |

### 7.3 Reduced Motion Support

| Scenario | Normal Behavior | Reduced Motion Behavior | Priority |
|----------|----------------|------------------------|----------|
| HUD appears | Slide-in animation | Fade-in (no translation) | P1 |
| HUD disappears | Slide-out animation | Fade-out (no translation) | P1 |
| Menu bar score update | Animated number change | Instant update (no animation) | P2 |

### 7.4 Color Contrast (WCAG AA)

| Element | Light Mode | Dark Mode | Min Ratio | Priority |
|---------|-----------|-----------|-----------|----------|
| HUD action name text | Dark text on blurred light bg | Light text on blurred dark bg | 4.5:1 | P0 |
| HUD shortcut display | Accent color on blurred bg | Accent color on blurred bg | 4.5:1 | P0 |
| HUD mouse rate percentage | Dark text on blurred bg | Light text on blurred bg | 4.5:1 | P0 |
| Settings labels | System label color on system bg | System label color on system bg | 4.5:1 | P0 |
| Settings secondary text | Secondary label color | Secondary label color | 3.0:1 (AA for large text) | P1 |
| Menu bar percentage | Menu bar text on menu bar bg | Adapts to system | 4.5:1 | P0 |

### 7.5 Optional Audio Cue (PRD Consideration)

| Scenario | Audio Behavior | Priority |
|----------|---------------|----------|
| HUD appears | Optional sound effect (off by default) | P2 |
| Settings toggle for audio cue | Toggle in Settings > General: "Play sound when HUD appears" | P2 |
| System volume muted | No sound regardless of setting | P2 |

---

## 8. Edge Cases & Error Scenarios

### 8.1 Permission Edge Cases

| Scenario | User Experience | System Behavior | Priority |
|----------|----------------|-----------------|----------|
| Accessibility not granted on launch | Onboarding shown with permission prompt | Check `AXIsProcessTrusted()` on launch, show onboarding if false | P0 |
| Accessibility revoked after initial grant | Alert: "Accessibility access lost. Keyboardy needs it to work. [Open System Settings]" | Monitor permission status, show alert when lost | P0 |
| Accessibility granted then app relaunched | Normal operation, skip onboarding | Persist onboarding-complete flag, re-check permission on launch | P0 |
| CGEvent tap fails to establish | Alert: "Keyboardy can't track mouse events. Try restarting." | Attempt re-establishment on next app activation, log failure | P1 |
| CGEvent tap drops mid-session | Silent re-establishment attempt | Detect tap invalidation, re-create tap, log event | P1 |

### 8.2 Application Edge Cases

| Scenario | User Experience | System Behavior | Priority |
|----------|----------------|-----------------|----------|
| App has no menu bar | Silent -- no tracking for that app | Log app as "no menu bar", skip scanning | P1 |
| App uses non-standard menus | Some shortcuts may not be detected | Log limitation, track what is detectable | P1 |
| App adds new menu items dynamically | New shortcuts discovered on re-scan | Re-scan triggered on app activation | P0 |
| App removed/uninstalled from Mac | TrackedApp persists in data | Optional: prune apps not seen in 90 days | P2 |
| Menu bar has submenu with 100+ items | Scan may take longer | Ensure scan still completes within 500ms, paginate if needed | P1 |
| Sandboxed app restricts AX API | Partial or no shortcuts discovered | Degrade gracefully, log limitation, still track what is visible | P1 |

### 8.3 HUD Edge Cases

| Scenario | User Experience | System Behavior | Priority |
|----------|----------------|-----------------|----------|
| User in fullscreen app | HUD suppressed | Detect fullscreen state, skip HUD, trigger on next eligible event after exiting fullscreen | P0 |
| User actively typing | HUD suppressed | Detect recent keystroke activity (within last 2 seconds), defer HUD | P1 |
| Multiple HUDs eligible simultaneously | Only one HUD shown | Queue eligible HUDs, show one at a time with minimum spacing | P1 |
| Screen recording active | HUD still shows | No suppression (HUD is part of workflow) | P2 |
| Display configuration changes during HUD | HUD repositions | Detect screen layout changes, update HUD frame | P2 |
| Very small display (e.g., MacBook Air 11") | HUD may be too large | Scale HUD size based on screen dimensions | P2 |

### 8.4 Data Edge Cases

| Scenario | User Experience | System Behavior | Priority |
|----------|----------------|-----------------|----------|
| Corrupted SwiftData store | Alert: "Keyboardy encountered a data error. Reset data?" | Offer reset, create backup before clearing | P1 |
| Very old data (>90 days) | Should not affect current metrics | Rolling window computation, old events excluded | P1 |
| 100% keyboard rate for all actions | Menu bar shows "100%", celebration message | No HUDs triggered (below threshold by design) | P1 |
| Zero events (brand new install) | Menu bar shows "--%", "Start using apps to track" | No HUDs, no errors, waiting state | P0 |
| Single app disabled while events are being logged | Events for that app stop | Immediately stop logging for disabled apps | P1 |
| All apps disabled | Warning: "No apps are being tracked" | No events logged, no HUDs triggered | P1 |
| Reset all data | Confirmation dialog, then clean slate | Delete all TrackedApps, ShortcutActions, ActionEvents | P1 |

### 8.5 System Condition Edge Cases

| Condition | Expected Behavior | Verification | Priority |
|-----------|-------------------|--------------|----------|
| Mac goes to sleep then wakes | Keyboardy resumes monitoring within 5 seconds | Event tap re-established, menu bar icon refreshes | P0 |
| User switches macOS accounts | Keyboardy runs independently per user session | Separate data stores per user | P2 |
| macOS update resets Accessibility permission | Onboarding re-shown for permission grant | Permission check on launch detects change | P1 |
| Low disk space | Events may fail to persist | Graceful error handling, no crash | P2 |
| Multiple displays connected/disconnected | HUD appears on correct display | Monitor for display changes, update HUD target screen | P1 |
| Mac in clamshell mode with external display | Normal operation on external display | Menu bar and HUD on external display | P2 |

---

## 9. Security & Privacy Testing

### 9.1 Data Security

| Test | Action | Expected Result | Priority |
|------|--------|-----------------|----------|
| Local-only data storage | Inspect all network traffic (Charles Proxy or similar) | ZERO network requests from Keyboardy | P0 |
| SwiftData location | Inspect Application Support directory | Data stored in app-specific container only | P0 |
| No analytics SDK | Inspect binary for embedded frameworks | No Firebase, Amplitude, Mixpanel, or similar frameworks | P0 |
| No tracking | Run with Little Snitch | No outbound connections | P0 |
| Data deletion works | Reset all data in Settings, inspect filesystem | SwiftData store cleared completely | P0 |

### 9.2 Privacy

| Test | Action | Expected Result | Priority |
|------|--------|-----------------|----------|
| PrivacyInfo.xcprivacy exists | Inspect app bundle | Manifest declares Accessibility API usage | P0 |
| No keystroke logging | Inspect what Behavior Tracker records | Only shortcut key combos matched against known shortcuts; no raw keystrokes logged | P0 |
| No screenshot capture | Inspect app behavior | App never captures screen content | P0 |
| No clipboard access | Inspect app entitlements and code | App does not read clipboard | P0 |
| Settings transparency | Open Settings | "What data does Keyboardy collect?" section explains exactly what is tracked | P1 |
| Data scope is clear | Inspect ActionEvent records | Events only contain: timestamp, type (mouse/keyboard), action reference, app reference. No additional metadata. | P0 |

---

## 10. Regression Testing

### 10.1 Smoke Test Checklist

**Duration**: 5 minutes
**Frequency**: Every build

- [ ] App launches without crash
- [ ] Menu bar icon appears
- [ ] Menu bar dropdown opens and shows efficiency score
- [ ] Settings window opens
- [ ] All three Settings tabs are navigable
- [ ] Toggling a setting persists
- [ ] App does not crash during 1 minute of idle background operation
- [ ] Quitting via menu bar dropdown works cleanly

### 10.2 Full Regression Suite

**Duration**: 1 hour
**Frequency**: Every release candidate

- [ ] All P0 unit tests pass (100%)
- [ ] All P0 integration tests pass (100%)
- [ ] All P0 UI tests pass (100%)
- [ ] All manual HUD test cases verified
- [ ] Accessibility audit passed (VoiceOver, keyboard navigation)
- [ ] Performance benchmarks met (CPU < 2%, memory < 50MB, HUD < 200ms)
- [ ] No memory leaks (Instruments check)
- [ ] Edge cases from Section 8 verified
- [ ] Security checklist from Section 9 completed
- [ ] Dark mode and light mode tested
- [ ] Clean install + onboarding flow works
- [ ] Upgrade from previous version preserves data

---

## 11. Beta Testing Strategy

### 11.1 Distribution Method

**v1.0 Distribution**: Direct download (notarized DMG)

**Rationale**: Keyboardy requires full Accessibility API access and CGEvent tap functionality that may be restricted in App Store sandboxed builds. Direct download provides:
- Full Accessibility entitlements without sandbox restrictions
- Faster iteration (no App Store review delays)
- Direct feedback loop with beta testers

**DMG Contents**:
- Keyboardy.app (notarized and stapled)
- README with setup instructions
- Uninstall instructions

### 11.2 Beta Test Plan

**Participants**: 10-20 external beta testers
**Duration**: 2 weeks before public release
**macOS Versions**: macOS 14.0 Sonoma, macOS 15.x Sequoia
**Hardware**: Apple Silicon (primary), Intel (secondary)

**Recruitment Criteria**:
- Mac power users (developers, designers, knowledge workers)
- Mix of keyboard-heavy and mouse-heavy users
- At least 2 testers on Intel Macs
- At least 2 testers on macOS 14 (oldest supported)
- At least 2 testers using multi-display setups

### 11.3 Feedback Collection

1. **In-app feedback**: Settings > "Send Feedback" -- opens email template with system info auto-filled
2. **GitHub Issues**: Private beta repo for bug reports
3. **Survey**: Email survey after 1 week:
   - "How often did the HUD feel helpful vs. distracting?" (1-5)
   - "Did the HUD frequency feel about right?" (Too frequent / About right / Too rare)
   - "Which apps did you use Keyboardy with?"
   - "Did you learn any new shortcuts?" (Yes, list them / No)
   - "What would you change?"
   - "Would you pay $29.99/yr for Keyboardy?" (Yes / Maybe / No)
4. **Crash reports**: Built-in crash log collection (local only, manually shared by user)

### 11.4 Beta Testing Focus Areas

**Week 1: Core Functionality**
- [ ] Onboarding completes successfully for all testers
- [ ] Shortcut Sniffer correctly discovers shortcuts for testers' primary apps
- [ ] Behavior Tracker correctly logs mouse and keyboard events
- [ ] HUD appears at appropriate times with correct content
- [ ] Menu bar shows accurate efficiency percentage
- [ ] Settings changes take effect immediately
- [ ] No crashes during normal usage

**Week 2: Real-World Endurance**
- [ ] CPU/memory remain within targets over multi-day sessions
- [ ] Battery impact is negligible
- [ ] HUD frequency feels "about right" (not nagging)
- [ ] At least 50% of testers report learning a new shortcut
- [ ] Edge cases: fullscreen suppression, sleep/wake, display changes
- [ ] Data accuracy: efficiency scores match tester expectations

### 11.5 Beta Success Criteria

**Before proceeding to public release**:
- [ ] Crash-free rate > 99.5%
- [ ] 0 P0 bugs reported in last 3 days
- [ ] Average "HUD helpfulness" rating > 3.5/5.0
- [ ] At least 75% of testers completed onboarding
- [ ] At least 50% of testers used Keyboardy for 5+ days
- [ ] CPU usage < 2% confirmed by at least 5 testers
- [ ] No data corruption reported
- [ ] All critical feedback addressed or documented for v1.1

---

## 12. Test Automation & CI/CD

### 12.1 CI/CD Integration

**Platform**: GitHub Actions
**Trigger**: On every pull request and merge to main

**Pipeline**:

```yaml
name: Keyboardy CI

on:
  pull_request:
    branches: [main]
  push:
    branches: [main]

jobs:
  test:
    runs-on: macos-14
    steps:
      - uses: actions/checkout@v4

      - name: Select Xcode version
        run: sudo xcode-select -s /Applications/Xcode_16.0.app

      - name: Build
        run: |
          xcodebuild clean build \
            -scheme Keyboardy \
            -destination 'platform=macOS'

      - name: Run Unit Tests
        run: |
          xcodebuild test \
            -scheme Keyboardy \
            -destination 'platform=macOS' \
            -only-testing:KeyboardyTests \
            -enableCodeCoverage YES

      - name: Run Integration Tests
        run: |
          xcodebuild test \
            -scheme Keyboardy \
            -destination 'platform=macOS' \
            -only-testing:KeyboardyIntegrationTests

      - name: Run UI Tests
        run: |
          xcodebuild test \
            -scheme Keyboardy \
            -destination 'platform=macOS' \
            -only-testing:KeyboardyUITests

      - name: Generate Code Coverage Report
        run: |
          xcrun xccov view --report \
            --json DerivedData/Logs/Test/*.xcresult > coverage.json

      - name: Verify Coverage Threshold
        run: |
          # Fail if coverage drops below 80%
          python3 -c "
          import json
          with open('coverage.json') as f:
              data = json.load(f)
          total = data.get('lineCoverage', 0) * 100
          print(f'Total coverage: {total:.1f}%')
          assert total >= 80, f'Coverage {total:.1f}% is below 80% threshold'
          "
```

### 12.2 Test Reports

**Code Coverage Report**:
- Target: 80%+ overall coverage
- Critical business logic: 95%+ coverage (ThresholdEngine, BehaviorTrackingService, ShortcutStore)
- View in Xcode: Product > Show Code Coverage

**Generate HTML test report**:
```bash
xcodebuild test \
  -scheme Keyboardy \
  -destination 'platform=macOS' \
  -resultBundlePath TestResults.xcresult

xcrun xcresulttool get --format json TestResults.xcresult
```

---

## 13. Bug Tracking

### 13.1 Bug Report Template

```markdown
**Title**: [Concise, descriptive bug title]

**Severity**: Critical / High / Medium / Low

**Priority**: P0 / P1 / P2 / P3

**Affected Version**: 1.0.0

**Environment**:
- Mac Model: MacBook Pro 14" (M3 Pro)
- macOS Version: 14.5
- Keyboardy Version: 1.0.0 (Build 42)
- Display Configuration: Single / Dual / Clamshell

**Steps to Reproduce**:
1. Launch Keyboardy
2. Open Xcode
3. Click Edit > Find and Replace 6 times
4. Observe HUD behavior

**Expected Behavior**:
Glassmorphic HUD should appear showing "Find and Replace -- Try: Cmd+Shift+H"

**Actual Behavior**:
HUD does not appear despite mouse rate exceeding threshold.

**Screenshots/Videos**:
[Attach if available]

**Console Logs**:
[Paste relevant log output from Console.app filtered to "Keyboardy"]

**Additional Context**:
This only happens when Xcode is in fullscreen mode.
```

### 13.2 Bug Severity Definitions

**Critical (P0)**:
- App crashes on launch
- Data loss or corruption
- Accessibility permission handling broken (blocks all functionality)
- CGEvent tap completely non-functional
- Fix immediately

**High (P1)**:
- Shortcut Sniffer fails for major apps (Xcode, VS Code, Safari)
- HUD never triggers despite conditions being met
- Menu bar icon shows incorrect data consistently
- Performance exceeds limits (CPU > 5%, memory > 100MB)
- Fix before next release

**Medium (P2)**:
- HUD position incorrect on specific display configuration
- Shortcut discovery misses some menu items in specific apps
- Settings change does not take effect until restart
- Minor calculation errors in efficiency percentage
- Fix in next minor update

**Low (P3)**:
- Cosmetic issues (HUD animation slightly off)
- Edge case behavior (rare display configurations)
- Minor VoiceOver label improvements
- Fix when convenient

---

## 14. Post-Launch Monitoring

### 14.1 Metrics to Track

**Crash Analytics** (Xcode Organizer):
- Crash-free rate: Target > 99.5%
- Top crashes by volume
- Crash trends over time

**Performance Monitoring**:
- App launch time (cold/warm) from MetricKit
- Background CPU average
- Memory usage trends
- Hang rate (main thread blocks > 250ms)

**Quality Signals** (from user feedback):
- Support ticket volume per week
- Common complaints (HUD too frequent, wrong shortcuts, etc.)
- Feature requests
- Positive feedback themes

### 14.2 Alerting Thresholds

**Critical** (investigate immediately):
- Crash rate > 1% in any 24-hour window
- Data corruption reports from any user

**High Priority** (investigate within 24 hours):
- Crash rate > 0.5%
- 3+ reports of same bug
- Performance regression (CPU > 5% sustained)

**Medium Priority** (review weekly):
- Crash rate > 0.1%
- Isolated bug reports
- Feature requests with 3+ votes

---

## 15. Test Documentation

### 15.1 Test Case Format

Each test case documents:
- **ID**: TC-XXX (e.g., TC-001)
- **Feature**: Feature name from PRD (e.g., "Shortcut Sniffer", "Smart HUD")
- **Priority**: P0 / P1 / P2
- **Type**: Unit / Integration / UI / Manual
- **Preconditions**: State before test
- **Steps**: Numbered steps
- **Expected Result**: Clear pass criteria
- **Actual Result**: Filled after execution
- **Status**: Pass / Fail / Blocked / Skipped
- **Notes**: Any observations

### 15.2 Test Coverage Matrix

| Feature (PRD) | Unit Tests | Integration Tests | UI Tests | Manual Tests | Coverage Target |
|---------------|------------|-------------------|----------|--------------|-----------------|
| F1: Shortcut Sniffer | AccessibilityService mock tests, ShortcutStore CRUD | Discovery pipeline integration | N/A (no UI surface) | Real-app scanning with Xcode, VS Code, Safari | 90% |
| F2: Behavior Tracker | BehaviorTrackingService calculations, ActionEvent model, debounce | EventMonitor + BehaviorTracker pipeline, data persistence | N/A (no UI surface) | Real mouse/keyboard event tracking | 90% |
| F3: Smart HUD | HUDContent construction, HUDPresenter mock | ThresholdEngine + HUDPresenter chain | Manual only (NSPanel) | Visual appearance, positioning, dismiss, dark/light mode | 85% |
| F4: Threshold Logic Engine | ThresholdEngine all boundary conditions | End-to-end menu click to HUD trigger | N/A | Edge cases (first launch, inactivity reset) | 95% |
| F5: Menu Bar Status | MenuBarViewModel, efficiency calculation, trend | Data-driven menu content | Menu bar dropdown existence, Settings access | Multi-display, empty state | 85% |
| F6: Settings & Configuration | SettingsViewModel, UserPreferences validation | Settings change propagation to ThresholdEngine | Full settings UI automation | VoiceOver, keyboard navigation | 90% |
| Onboarding | N/A | Permission check pipeline | Onboarding flow (mocked permission) | Real permission grant flow | 80% |

---

## 16. Release Readiness Checklist

Before distributing the notarized DMG:

### 16.1 Testing Complete
- [ ] All P0 unit tests pass (100%)
- [ ] All P1 unit tests pass (> 95%)
- [ ] All P0 integration tests pass (100%)
- [ ] All P0 UI tests pass (100%)
- [ ] No P0 bugs open
- [ ] No P1 bugs open (or accepted as known issues with workarounds)
- [ ] Code coverage > 80% overall
- [ ] Critical path coverage > 95% (ThresholdEngine, BehaviorTrackingService)
- [ ] Performance benchmarks met:
  - [ ] CPU < 2% idle, < 5% active
  - [ ] Memory < 50MB resident
  - [ ] HUD < 200ms appearance
  - [ ] Menu scan < 500ms
- [ ] Memory leak check passed (Instruments Allocations)
- [ ] Accessibility audit passed (VoiceOver, keyboard navigation)
- [ ] Security checklist passed (no network, local data only)

### 16.2 Manual Testing
- [ ] Full regression suite completed
- [ ] Onboarding flow tested on fresh install (Accessibility permission grant)
- [ ] HUD appearance verified in all 5 positions
- [ ] HUD dark mode and light mode verified
- [ ] HUD reduced motion verified
- [ ] Fullscreen suppression verified
- [ ] Sleep/wake cycle tested (monitoring resumes)
- [ ] Multi-display tested (HUD on correct display)
- [ ] Tested on macOS 14.0 Sonoma (minimum version)
- [ ] Tested on macOS 15.x Sequoia (latest)
- [ ] Tested on Apple Silicon Mac
- [ ] Tested on Intel Mac (if Universal Binary)
- [ ] Settings persistence across app restart verified

### 16.3 Beta Testing
- [ ] Beta testing completed (2 weeks, 10-20 testers)
- [ ] Crash-free rate > 99.5%
- [ ] All critical beta feedback addressed
- [ ] No new crashes in last 48 hours
- [ ] CPU/memory targets confirmed by multiple testers

### 16.4 Final Checks
- [ ] App notarized and stapled
- [ ] DMG created and tested on clean Mac
- [ ] PrivacyInfo.xcprivacy accurate and complete
- [ ] Universal Binary (Apple Silicon + Intel) if targeted
- [ ] App version and build number set correctly
- [ ] Minimum macOS version set to 14.0 in Info.plist
- [ ] LSUIElement = true in Info.plist (menu bar agent)

---

## Appendix A: Test Data

### A.1 Test Tracked Apps

```json
{
  "apps": [
    {
      "bundleID": "com.apple.Xcode",
      "displayName": "Xcode",
      "isEnabled": true,
      "shortcuts": [
        {"actionName": "Copy", "menuPath": "Edit > Copy", "keyCombo": "C", "modifiers": "command"},
        {"actionName": "Paste", "menuPath": "Edit > Paste", "keyCombo": "V", "modifiers": "command"},
        {"actionName": "Find and Replace", "menuPath": "Edit > Find > Find and Replace", "keyCombo": "H", "modifiers": "command+shift"},
        {"actionName": "Open Quickly", "menuPath": "File > Open Quickly", "keyCombo": "O", "modifiers": "command+shift"},
        {"actionName": "Build", "menuPath": "Product > Build", "keyCombo": "B", "modifiers": "command"}
      ]
    },
    {
      "bundleID": "com.microsoft.VSCode",
      "displayName": "Visual Studio Code",
      "isEnabled": true,
      "shortcuts": [
        {"actionName": "Toggle Sidebar", "menuPath": "View > Toggle Sidebar", "keyCombo": "B", "modifiers": "command"},
        {"actionName": "Find in Files", "menuPath": "Edit > Find in Files", "keyCombo": "F", "modifiers": "command+shift"},
        {"actionName": "Toggle Terminal", "menuPath": "View > Terminal", "keyCombo": "`", "modifiers": "command"}
      ]
    },
    {
      "bundleID": "com.apple.Safari",
      "displayName": "Safari",
      "isEnabled": true,
      "shortcuts": [
        {"actionName": "New Tab", "menuPath": "File > New Tab", "keyCombo": "T", "modifiers": "command"},
        {"actionName": "Close Tab", "menuPath": "File > Close Tab", "keyCombo": "W", "modifiers": "command"}
      ]
    }
  ]
}
```

### A.2 Test Action Events

```json
{
  "scenarios": {
    "high_mouse_rate": {
      "description": "User who heavily relies on mouse for Find and Replace",
      "events": [
        {"type": "mouse", "action": "Find and Replace", "app": "com.apple.Xcode", "count": 8},
        {"type": "keyboard", "action": "Find and Replace", "app": "com.apple.Xcode", "count": 2}
      ],
      "expectedMouseRate": 80,
      "expectedHUDTrigger": true
    },
    "low_mouse_rate": {
      "description": "User who mostly uses keyboard shortcuts",
      "events": [
        {"type": "mouse", "action": "Copy", "app": "com.apple.Xcode", "count": 2},
        {"type": "keyboard", "action": "Copy", "app": "com.apple.Xcode", "count": 15}
      ],
      "expectedMouseRate": 12,
      "expectedHUDTrigger": false
    },
    "below_minimum_count": {
      "description": "Not enough data to trigger HUD",
      "events": [
        {"type": "mouse", "action": "Open Quickly", "app": "com.apple.Xcode", "count": 3}
      ],
      "expectedMouseRate": 100,
      "expectedHUDTrigger": false
    },
    "learning_progression": {
      "description": "User learning a shortcut over time",
      "phases": [
        {"day": 1, "mouse": 10, "keyboard": 0, "mouseRate": 100},
        {"day": 3, "mouse": 5, "keyboard": 5, "mouseRate": 67},
        {"day": 7, "mouse": 2, "keyboard": 8, "mouseRate": 40}
      ]
    }
  }
}
```

### A.3 Test User Preferences

```json
{
  "default": {
    "mouseRateThreshold": 70,
    "minActionCount": 5,
    "cooldownMinutes": 30,
    "hudPosition": "topRight",
    "hudSize": "medium",
    "autoDismissSeconds": 4,
    "launchAtLogin": false,
    "showMenuBarIcon": true
  },
  "aggressive": {
    "mouseRateThreshold": 50,
    "minActionCount": 3,
    "cooldownMinutes": 10,
    "hudPosition": "center",
    "hudSize": "large",
    "autoDismissSeconds": 6,
    "launchAtLogin": true,
    "showMenuBarIcon": true
  },
  "relaxed": {
    "mouseRateThreshold": 90,
    "minActionCount": 20,
    "cooldownMinutes": 240,
    "hudPosition": "bottomRight",
    "hudSize": "small",
    "autoDismissSeconds": 2,
    "launchAtLogin": true,
    "showMenuBarIcon": true
  }
}
```

---

## Appendix B: Glossary

- **P0**: Critical priority -- must be fixed before release
- **P1**: High priority -- should be fixed before release
- **P2**: Medium priority -- can be deferred to next release
- **P3**: Low priority -- backlog
- **SUT**: System Under Test
- **Mock**: Simulated object that records interactions for verification
- **Stub**: Object that returns predefined data
- **CGEvent Tap**: macOS API for intercepting system-level input events globally
- **AXUIElement**: macOS Accessibility API object representing a UI element
- **HUD**: Heads-Up Display -- the glassmorphic overlay notification
- **Mouse Rate**: Percentage of times an action was performed via mouse click vs. keyboard shortcut
- **Threshold Engine**: Logic that evaluates three conditions before triggering a HUD
- **Action Ledger**: Per-app record of all tracked actions with mouse/keyboard counts
- **ModelContainer**: SwiftData container that manages the data store
- **ModelContext**: SwiftData context for reading/writing data within a container
- **In-memory ModelContainer**: A ModelContainer that stores data in RAM only (for test isolation)
- **LSUIElement**: Info.plist key that makes an app a menu bar agent (no Dock icon)

---

**Document History**:
| Version | Date | Author | Changes |
|---------|------|--------|---------|
| 1.0.0 | 2026-02-20 | QA Engineer AI | Initial test specification created |
