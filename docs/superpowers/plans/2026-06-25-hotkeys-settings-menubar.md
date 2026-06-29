# Hotkeys, Settings, and Menu Bar Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Wire global hotkey registration (Carbon), a Settings window (API keys + hotkey display), and a menu bar item so AI actions can be triggered by keyboard shortcuts and API keys can be configured without touching the source code.

**Architecture:** `HotkeyManager` registers Carbon `RegisterEventHotKey` handles, reads the clipboard on fire, and publishes `.aiActionRequested` + switches HUD to `.expanded(.aiAction)`. `SettingsViewModel` (@Observable) bridges `SecureSettingsStore` (Keychain) and `HotkeyManager` (UserDefaults bindings) for the SwiftUI settings UI. `SettingsWindowController` wraps an `NSWindow` + `NSHostingController<SettingsView>`. `MenuBarController` (NSObject subclass) owns an `NSStatusItem` whose menu opens the settings window and quits.

**Tech Stack:** Swift 5.9, SwiftUI, AppKit, Carbon.framework (`RegisterEventHotKey` / `InstallEventHandler`), Security.framework (existing `SecureSettingsStore`), Foundation `UserDefaults`, XCTest

## Global Constraints

- macOS 14.0+; Swift 5.9; `SWIFT_STRICT_CONCURRENCY = complete`
- All new classes that access `@MainActor` types must be `@MainActor`
- `@Observable` (NOT `ObservableObject`/`@Published`) for all new observable classes
- Carbon `RegisterEventHotKey` used for global hotkeys — no Accessibility permission required
- `clipboardSnapshot` read from `NSPasteboard.general` MUST NEVER be logged at any level
- API keys NEVER logged, NEVER stored in UserDefaults — Keychain only (existing `SecureSettingsStore`)
- Hotkey bindings stored in `UserDefaults` (not Keychain — they are not secrets)
- No sandbox entitlement; no third-party dependencies

---

## File Map

**New files:**
- `Sources/HotkeyManager/HotkeyBinding.swift` — `HotkeyBinding` Codable struct: `keyCode`, `modifiers`, `displayString`, `defaultBinding(for:)`
- `Sources/HotkeyManager/HotkeyManager.swift` — Carbon hotkey registration, clipboard read, EventBus publish, UserDefaults binding storage
- `Sources/Settings/SettingsViewModel.swift` — `@Observable @MainActor` bridge over `SecureSettingsStore` + `HotkeyManager`
- `Sources/Settings/APIKeysView.swift` — `SecureField` + Save/Clear per provider
- `Sources/Settings/HotkeysView.swift` — read-only table: action name → binding display string
- `Sources/Settings/SettingsView.swift` — `TabView` root (API Keys + Hotkeys tabs)
- `Sources/Settings/SettingsWindowController.swift` — `NSObject` + `NSWindowDelegate`, creates `NSWindow` on demand
- `Sources/MenuBar/MenuBarController.swift` — `NSObject` subclass, `NSStatusItem` + `NSMenu`
- `Tests/HotkeyManagerTests/HotkeyBindingTests.swift` — tests for display strings, default bindings, UserDefaults persistence, Carbon ID uniqueness
- `Tests/SettingsTests/SettingsViewModelTests.swift` — tests for key save/clear/status via isolated `SecureSettingsStore`

**Modified files:**
- `Sources/NotchCore/AppEvent.swift` — add `CaseIterable` to `HotkeyID`
- `NotchProApp/main.swift` — create `HotkeyManager`, `SettingsWindowController`, `MenuBarController`; call `hotkeyManager.start()`, `menuBarController.setup()`; add `hotkeyManager.stop()` in termination

---

## Task 1: CaseIterable on HotkeyID + HotkeyBinding

**Files:**
- Modify: `Sources/NotchCore/AppEvent.swift`
- Create: `Sources/HotkeyManager/HotkeyBinding.swift`
- Create: `Tests/HotkeyManagerTests/HotkeyBindingTests.swift`

**Interfaces:**
- Consumes: `HotkeyID` (existing in `AppEvent.swift`), `import Carbon.HIToolbox`
- Produces: `HotkeyBinding` struct — `init(keyCode: UInt32, modifiers: UInt32)`, `displayString: String`, `static func defaultBinding(for: HotkeyID) -> HotkeyBinding`

- [ ] **Step 1: Add CaseIterable to HotkeyID in AppEvent.swift**

Open `Sources/NotchCore/AppEvent.swift`. Change the `HotkeyID` declaration line from:

```swift
enum HotkeyID: String, Sendable, Equatable {
```

to:

```swift
enum HotkeyID: String, Sendable, Equatable, CaseIterable {
```

- [ ] **Step 2: Write failing tests**

```swift
// Tests/HotkeyManagerTests/HotkeyBindingTests.swift
import XCTest
import Carbon.HIToolbox
@testable import NotchPro

@MainActor
final class HotkeyBindingTests: XCTestCase {

    func test_defaultBinding_summarize_keyCodeIsS() {
        let binding = HotkeyBinding.defaultBinding(for: .aiSummarize)
        XCTAssertEqual(binding.keyCode, UInt32(kVK_ANSI_S))
    }

    func test_defaultBinding_explain_keyCodeIsE() {
        let binding = HotkeyBinding.defaultBinding(for: .aiExplain)
        XCTAssertEqual(binding.keyCode, UInt32(kVK_ANSI_E))
    }

    func test_defaultBinding_fixGrammar_keyCodeIsG() {
        let binding = HotkeyBinding.defaultBinding(for: .aiFixGrammar)
        XCTAssertEqual(binding.keyCode, UInt32(kVK_ANSI_G))
    }

    func test_defaultBinding_translate_keyCodeIsT() {
        let binding = HotkeyBinding.defaultBinding(for: .aiTranslate)
        XCTAssertEqual(binding.keyCode, UInt32(kVK_ANSI_T))
    }

    func test_defaultBinding_explainError_keyCodeIsX() {
        let binding = HotkeyBinding.defaultBinding(for: .aiExplainError)
        XCTAssertEqual(binding.keyCode, UInt32(kVK_ANSI_X))
    }

    func test_defaultBinding_allUseOptionCmd() {
        let expected = UInt32(optionKey | cmdKey)
        for id in HotkeyID.allCases {
            XCTAssertEqual(HotkeyBinding.defaultBinding(for: id).modifiers, expected, "Failed for \(id)")
        }
    }

    func test_defaultBinding_allKeysAreUnique() {
        let keyCodes = HotkeyID.allCases.map { HotkeyBinding.defaultBinding(for: $0).keyCode }
        XCTAssertEqual(Set(keyCodes).count, HotkeyID.allCases.count)
    }

    func test_displayString_optionCmdS() {
        let binding = HotkeyBinding(keyCode: UInt32(kVK_ANSI_S), modifiers: UInt32(optionKey | cmdKey))
        XCTAssertEqual(binding.displayString, "⌥⌘S")
    }

    func test_displayString_optionCmdE() {
        let binding = HotkeyBinding(keyCode: UInt32(kVK_ANSI_E), modifiers: UInt32(optionKey | cmdKey))
        XCTAssertEqual(binding.displayString, "⌥⌘E")
    }

    func test_displayString_cmdOnly() {
        let binding = HotkeyBinding(keyCode: UInt32(kVK_ANSI_S), modifiers: UInt32(cmdKey))
        XCTAssertEqual(binding.displayString, "⌘S")
    }

    func test_codable_roundtrip() throws {
        let original = HotkeyBinding(keyCode: 7, modifiers: 2304)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(HotkeyBinding.self, from: data)
        XCTAssertEqual(original, decoded)
    }
}
```

- [ ] **Step 3: Run tests to verify compile failure**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/HotkeyBindingTests 2>&1 | grep -E "(error:|FAIL)"
```

Expected: compile error — `HotkeyBinding` not found.

- [ ] **Step 4: Create HotkeyBinding.swift**

```swift
// Sources/HotkeyManager/HotkeyBinding.swift
import Foundation
import Carbon.HIToolbox

struct HotkeyBinding: Codable, Equatable, Sendable {
    let keyCode: UInt32
    let modifiers: UInt32

    // e.g. "⌥⌘S"
    var displayString: String {
        var parts: [String] = []
        if modifiers & UInt32(controlKey) != 0 { parts.append("⌃") }
        if modifiers & UInt32(optionKey) != 0  { parts.append("⌥") }
        if modifiers & UInt32(shiftKey) != 0   { parts.append("⇧") }
        if modifiers & UInt32(cmdKey) != 0     { parts.append("⌘") }
        parts.append(keyCharacter)
        return parts.joined()
    }

    private var keyCharacter: String {
        switch Int(keyCode) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        default: return "?"
        }
    }

    static func defaultBinding(for id: HotkeyID) -> HotkeyBinding {
        let optCmd = UInt32(optionKey | cmdKey)
        switch id {
        case .aiSummarize:   return HotkeyBinding(keyCode: UInt32(kVK_ANSI_S), modifiers: optCmd)
        case .aiExplain:     return HotkeyBinding(keyCode: UInt32(kVK_ANSI_E), modifiers: optCmd)
        case .aiFixGrammar:  return HotkeyBinding(keyCode: UInt32(kVK_ANSI_G), modifiers: optCmd)
        case .aiTranslate:   return HotkeyBinding(keyCode: UInt32(kVK_ANSI_T), modifiers: optCmd)
        case .aiExplainError: return HotkeyBinding(keyCode: UInt32(kVK_ANSI_X), modifiers: optCmd)
        }
    }
}
```

- [ ] **Step 5: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/HotkeyBindingTests 2>&1 | grep -E "(Test Suite|passed|FAIL|error:)"
```

Expected: `Test Suite 'HotkeyBindingTests' passed`

- [ ] **Step 6: Commit**

```bash
git add Sources/NotchCore/AppEvent.swift \
        Sources/HotkeyManager/HotkeyBinding.swift \
        Tests/HotkeyManagerTests/HotkeyBindingTests.swift
git commit -m "feat: add HotkeyBinding, default bindings, CaseIterable on HotkeyID"
```

---

## Task 2: HotkeyManager

**Files:**
- Create: `Sources/HotkeyManager/HotkeyManager.swift`
- Create: `Tests/HotkeyManagerTests/HotkeyManagerTests.swift`

**Interfaces:**
- Consumes: `HotkeyBinding` (Task 1), `EventBus`, `AppState`, `HotkeyID.allCases`, `AIActionID`, Carbon `RegisterEventHotKey` / `InstallEventHandler`
- Produces: `HotkeyManager` — `init(bus:appState:defaults:)`, `start()`, `stop()`, `binding(for:) -> HotkeyBinding`, `setBinding(_:for:)`, `static func carbonID(for:) -> UInt32`, `static func aiActionID(for:) -> AIActionID`

- [ ] **Step 1: Write failing tests**

```swift
// Tests/HotkeyManagerTests/HotkeyManagerTests.swift
import XCTest
import Carbon.HIToolbox
@testable import NotchPro

@MainActor
final class HotkeyManagerTests: XCTestCase {
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        defaults = UserDefaults(suiteName: "com.notchpro.test.\(UUID().uuidString)")!
    }

    override func tearDown() {
        defaults.removeSuite(named: defaults.domainForApp ?? "")
        super.tearDown()
    }

    func test_binding_returnsDefault_whenNoStoredValue() {
        let manager = HotkeyManager(bus: EventBus(), appState: AppState(), defaults: defaults)
        let binding = manager.binding(for: .aiSummarize)
        XCTAssertEqual(binding, HotkeyBinding.defaultBinding(for: .aiSummarize))
    }

    func test_setBinding_persistsThenReturnsNewValue() {
        let manager = HotkeyManager(bus: EventBus(), appState: AppState(), defaults: defaults)
        let newBinding = HotkeyBinding(keyCode: UInt32(kVK_ANSI_A), modifiers: UInt32(optionKey | cmdKey))
        manager.setBinding(newBinding, for: .aiSummarize)
        XCTAssertEqual(manager.binding(for: .aiSummarize), newBinding)
    }

    func test_setBinding_survivesNewManagerInstance() {
        let manager1 = HotkeyManager(bus: EventBus(), appState: AppState(), defaults: defaults)
        let newBinding = HotkeyBinding(keyCode: UInt32(kVK_ANSI_B), modifiers: UInt32(optionKey | cmdKey))
        manager1.setBinding(newBinding, for: .aiExplain)

        let manager2 = HotkeyManager(bus: EventBus(), appState: AppState(), defaults: defaults)
        XCTAssertEqual(manager2.binding(for: .aiExplain), newBinding)
    }

    func test_carbonID_isUniquePerHotkeyID() {
        let ids = HotkeyID.allCases.map { HotkeyManager.carbonID(for: $0) }
        XCTAssertEqual(Set(ids).count, HotkeyID.allCases.count)
    }

    func test_carbonID_rangeStartsAt1() {
        for id in HotkeyID.allCases {
            XCTAssertGreaterThan(HotkeyManager.carbonID(for: id), 0)
        }
    }

    func test_aiActionID_coversAllHotkeyIDs() {
        for id in HotkeyID.allCases {
            let actionID = HotkeyManager.aiActionID(for: id)
            XCTAssertNotNil(actionID)
        }
    }

    func test_aiActionID_mapsCorrectly() {
        XCTAssertEqual(HotkeyManager.aiActionID(for: .aiSummarize), .summarize)
        XCTAssertEqual(HotkeyManager.aiActionID(for: .aiExplain), .explain)
        XCTAssertEqual(HotkeyManager.aiActionID(for: .aiFixGrammar), .fixGrammar)
        XCTAssertEqual(HotkeyManager.aiActionID(for: .aiTranslate), .translate)
        XCTAssertEqual(HotkeyManager.aiActionID(for: .aiExplainError), .explainError)
    }
}
```

Note: `defaults.domainForApp` does not exist. Replace the tearDown with:

```swift
override func tearDown() {
    // suiteName is not directly readable back; just remove all keys we might have set
    for id in HotkeyID.allCases {
        defaults.removeObject(forKey: "com.notchpro.hotkey.\(id.rawValue)")
    }
    super.tearDown()
}
```

- [ ] **Step 2: Run tests to verify compile failure**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/HotkeyManagerTests 2>&1 | grep -E "(error:|FAIL)"
```

Expected: compile error — `HotkeyManager` not found.

- [ ] **Step 3: Create HotkeyManager.swift**

```swift
// Sources/HotkeyManager/HotkeyManager.swift
import AppKit
import Carbon.HIToolbox
import os

// Carbon event callback — must be @convention(c); receives HotkeyManager via refcon.
private let carbonHotkeyCallback: EventHandlerProcPtr = { _, event, refcon -> OSStatus in
    guard let event, let refcon else { return OSStatus(eventNotHandledErr) }
    var hotKeyID = EventHotKeyID()
    let err = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    guard err == noErr else { return OSStatus(eventNotHandledErr) }
    let manager = Unmanaged<HotkeyManager>.fromOpaque(refcon).takeUnretainedValue()
    Task { @MainActor in
        manager.handleHotkeyFired(carbonID: hotKeyID.id)
    }
    return noErr
}

@MainActor
final class HotkeyManager {
    // "NP01" as OSType — uniquely identifies this app's hotkeys in the Carbon event system
    private static let hotkeySig: UInt32 = 0x4E503031

    private let bus: EventBus
    private let appState: AppState
    private let defaults: UserDefaults
    private let logger = Logger(subsystem: "com.notchpro.app", category: "hotkeyManager")

    private var eventHandlerRef: EventHandlerRef?
    private var registeredRefs: [HotkeyID: EventHotKeyRef?] = [:]

    init(bus: EventBus, appState: AppState, defaults: UserDefaults = .standard) {
        self.bus = bus
        self.appState = appState
        self.defaults = defaults
    }

    func start() {
        installCarbonEventHandler()
        for id in HotkeyID.allCases {
            register(id)
        }
    }

    func stop() {
        for id in HotkeyID.allCases {
            if let ref = registeredRefs[id], let r = ref {
                UnregisterEventHotKey(r)
            }
        }
        registeredRefs.removeAll()
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
            eventHandlerRef = nil
        }
    }

    // MARK: - Binding storage

    func binding(for id: HotkeyID) -> HotkeyBinding {
        let key = userDefaultsKey(for: id)
        guard let data = defaults.data(forKey: key),
              let binding = try? JSONDecoder().decode(HotkeyBinding.self, from: data) else {
            return HotkeyBinding.defaultBinding(for: id)
        }
        return binding
    }

    func setBinding(_ binding: HotkeyBinding, for id: HotkeyID) {
        let key = userDefaultsKey(for: id)
        if let data = try? JSONEncoder().encode(binding) {
            defaults.set(data, forKey: key)
        }
        // Re-register this hotkey with the updated binding
        if eventHandlerRef != nil {
            if let old = registeredRefs[id], let r = old {
                UnregisterEventHotKey(r)
            }
            register(id)
        }
    }

    // MARK: - Static mappings

    static func carbonID(for id: HotkeyID) -> UInt32 {
        switch id {
        case .aiSummarize:   return 1
        case .aiExplain:     return 2
        case .aiFixGrammar:  return 3
        case .aiTranslate:   return 4
        case .aiExplainError: return 5
        }
    }

    static func aiActionID(for id: HotkeyID) -> AIActionID {
        switch id {
        case .aiSummarize:   return .summarize
        case .aiExplain:     return .explain
        case .aiFixGrammar:  return .fixGrammar
        case .aiTranslate:   return .translate
        case .aiExplainError: return .explainError
        }
    }

    // MARK: - Internal

    func handleHotkeyFired(carbonID id: UInt32) {
        guard let hotkeyID = HotkeyID.allCases.first(where: { Self.carbonID(for: $0) == id }) else {
            return
        }
        // clipboardSnapshot MUST NEVER be logged — see production-readiness.md §4.1
        let clipboardSnapshot = NSPasteboard.general.string(forType: .string) ?? ""
        let actionID = Self.aiActionID(for: hotkeyID)
        appState.hudPresentation = .expanded(.aiAction)
        bus.publish(.aiActionRequested(actionID: actionID, clipboardSnapshot: clipboardSnapshot))
        logger.info("HotkeyManager: hotkey fired, action=\(actionID.rawValue)")
    }

    private func installCarbonEventHandler() {
        guard eventHandlerRef == nil else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            carbonHotkeyCallback,
            1,
            &eventType,
            selfPtr,
            &eventHandlerRef
        )
        if status != noErr {
            logger.error("HotkeyManager: InstallEventHandler failed, status=\(status)")
        }
    }

    private func register(_ id: HotkeyID) {
        let b = binding(for: id)
        var ref: EventHotKeyRef?
        var hkID = EventHotKeyID(signature: Self.hotkeySig, id: Self.carbonID(for: id))
        let status = RegisterEventHotKey(
            b.keyCode,
            b.modifiers,
            hkID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if status == noErr {
            registeredRefs[id] = ref
        } else {
            logger.warning("HotkeyManager: failed to register hotkey \(id.rawValue), status=\(status)")
        }
    }

    private func userDefaultsKey(for id: HotkeyID) -> String {
        "com.notchpro.hotkey.\(id.rawValue)"
    }
}
```

- [ ] **Step 4: Fix the tearDown in HotkeyManagerTests**

Replace the `tearDown` in `HotkeyManagerTests.swift` with the version that doesn't reference `.domainForApp`:

```swift
override func tearDown() {
    for id in HotkeyID.allCases {
        defaults.removeObject(forKey: "com.notchpro.hotkey.\(id.rawValue)")
    }
    super.tearDown()
}
```

- [ ] **Step 5: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/HotkeyManagerTests 2>&1 | grep -E "(Test Suite|passed|FAIL|error:)"
```

Expected: `Test Suite 'HotkeyManagerTests' passed`

- [ ] **Step 6: Commit**

```bash
git add Sources/HotkeyManager/HotkeyManager.swift \
        Tests/HotkeyManagerTests/HotkeyManagerTests.swift
git commit -m "feat: add HotkeyManager with Carbon hotkey registration and UserDefaults binding storage"
```

---

## Task 3: SettingsViewModel + Settings UI + SettingsWindowController

**Files:**
- Create: `Sources/Settings/SettingsViewModel.swift`
- Create: `Sources/Settings/APIKeysView.swift`
- Create: `Sources/Settings/HotkeysView.swift`
- Create: `Sources/Settings/SettingsView.swift`
- Create: `Sources/Settings/SettingsWindowController.swift`
- Create: `Tests/SettingsTests/SettingsViewModelTests.swift`

**Interfaces:**
- Consumes: `SecureSettingsStore`, `HotkeyManager`, `HotkeyBinding`, `HotkeyID.allCases`, `AIProviderID`
- Produces: `SettingsViewModel` — `claudeHasKey: Bool`, `openAIHasKey: Bool`, `claudeKeyInput: String`, `openAIKeyInput: String`, `saveClaudeKey() throws`, `saveOpenAIKey() throws`, `clearClaudeKey() throws`, `clearOpenAIKey() throws`, `refreshKeyStatus()`, `binding(for:) -> HotkeyBinding`
- Produces: `SettingsWindowController` — `showWindow()`

- [ ] **Step 1: Write failing tests**

```swift
// Tests/SettingsTests/SettingsViewModelTests.swift
import XCTest
@testable import NotchPro

@MainActor
final class SettingsViewModelTests: XCTestCase {
    private var store: SecureSettingsStore!
    private var hotkeyManager: HotkeyManager!
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        store = SecureSettingsStore(service: "com.notchpro.test.\(UUID().uuidString)")
        defaults = UserDefaults(suiteName: "com.notchpro.test.\(UUID().uuidString)")!
        hotkeyManager = HotkeyManager(bus: EventBus(), appState: AppState(), defaults: defaults)
    }

    override func tearDown() {
        try? store.deleteAPIKey(for: .claude)
        try? store.deleteAPIKey(for: .openAI)
        for id in HotkeyID.allCases {
            defaults.removeObject(forKey: "com.notchpro.hotkey.\(id.rawValue)")
        }
        super.tearDown()
    }

    func test_initialState_claudeHasKey_false_whenKeychainEmpty() {
        let vm = SettingsViewModel(secureStore: store, hotkeyManager: hotkeyManager)
        XCTAssertFalse(vm.claudeHasKey)
    }

    func test_initialState_openAIHasKey_false_whenKeychainEmpty() {
        let vm = SettingsViewModel(secureStore: store, hotkeyManager: hotkeyManager)
        XCTAssertFalse(vm.openAIHasKey)
    }

    func test_saveClaudeKey_storesInKeychain() throws {
        let vm = SettingsViewModel(secureStore: store, hotkeyManager: hotkeyManager)
        vm.claudeKeyInput = "sk-ant-test123"
        try vm.saveClaudeKey()
        XCTAssertEqual(store.apiKey(for: .claude), "sk-ant-test123")
    }

    func test_saveClaudeKey_updatesHasKey_true() throws {
        let vm = SettingsViewModel(secureStore: store, hotkeyManager: hotkeyManager)
        vm.claudeKeyInput = "sk-ant-test123"
        try vm.saveClaudeKey()
        XCTAssertTrue(vm.claudeHasKey)
    }

    func test_saveOpenAIKey_storesInKeychain() throws {
        let vm = SettingsViewModel(secureStore: store, hotkeyManager: hotkeyManager)
        vm.openAIKeyInput = "sk-openai-test456"
        try vm.saveOpenAIKey()
        XCTAssertEqual(store.apiKey(for: .openAI), "sk-openai-test456")
    }

    func test_clearClaudeKey_removesFromKeychain() throws {
        try store.setAPIKey("sk-ant-test", for: .claude)
        let vm = SettingsViewModel(secureStore: store, hotkeyManager: hotkeyManager)
        try vm.clearClaudeKey()
        XCTAssertNil(store.apiKey(for: .claude))
    }

    func test_clearClaudeKey_updatesHasKey_false() throws {
        try store.setAPIKey("sk-ant-test", for: .claude)
        let vm = SettingsViewModel(secureStore: store, hotkeyManager: hotkeyManager)
        try vm.clearClaudeKey()
        XCTAssertFalse(vm.claudeHasKey)
    }

    func test_clearClaudeKey_clearsInput() throws {
        try store.setAPIKey("sk-ant-test", for: .claude)
        let vm = SettingsViewModel(secureStore: store, hotkeyManager: hotkeyManager)
        vm.claudeKeyInput = "something"
        try vm.clearClaudeKey()
        XCTAssertEqual(vm.claudeKeyInput, "")
    }

    func test_refreshKeyStatus_reflectsKeychainChanges() throws {
        let vm = SettingsViewModel(secureStore: store, hotkeyManager: hotkeyManager)
        XCTAssertFalse(vm.claudeHasKey)
        try store.setAPIKey("sk-ant-test", for: .claude)
        vm.refreshKeyStatus()
        XCTAssertTrue(vm.claudeHasKey)
    }

    func test_binding_delegatesToHotkeyManager() {
        let vm = SettingsViewModel(secureStore: store, hotkeyManager: hotkeyManager)
        let expected = HotkeyBinding.defaultBinding(for: .aiSummarize)
        XCTAssertEqual(vm.binding(for: .aiSummarize), expected)
    }

    func test_saveClaudeKey_emptyInput_doesNotSave() throws {
        let vm = SettingsViewModel(secureStore: store, hotkeyManager: hotkeyManager)
        vm.claudeKeyInput = ""
        try vm.saveClaudeKey()
        XCTAssertNil(store.apiKey(for: .claude))
        XCTAssertFalse(vm.claudeHasKey)
    }
}
```

- [ ] **Step 2: Run tests to verify compile failure**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/SettingsViewModelTests 2>&1 | grep -E "(error:|FAIL)"
```

Expected: compile error — `SettingsViewModel` not found.

- [ ] **Step 3: Create SettingsViewModel.swift**

```swift
// Sources/Settings/SettingsViewModel.swift
import Observation

@Observable
@MainActor
final class SettingsViewModel {
    var claudeKeyInput: String = ""
    var openAIKeyInput: String = ""
    private(set) var claudeHasKey: Bool = false
    private(set) var openAIHasKey: Bool = false

    private let secureStore: SecureSettingsStore
    let hotkeyManager: HotkeyManager

    init(secureStore: SecureSettingsStore, hotkeyManager: HotkeyManager) {
        self.secureStore = secureStore
        self.hotkeyManager = hotkeyManager
        refreshKeyStatus()
    }

    func saveClaudeKey() throws {
        guard !claudeKeyInput.isEmpty else { return }
        try secureStore.setAPIKey(claudeKeyInput, for: .claude)
        claudeHasKey = true
    }

    func saveOpenAIKey() throws {
        guard !openAIKeyInput.isEmpty else { return }
        try secureStore.setAPIKey(openAIKeyInput, for: .openAI)
        openAIHasKey = true
    }

    func clearClaudeKey() throws {
        try secureStore.deleteAPIKey(for: .claude)
        claudeKeyInput = ""
        claudeHasKey = false
    }

    func clearOpenAIKey() throws {
        try secureStore.deleteAPIKey(for: .openAI)
        openAIKeyInput = ""
        openAIHasKey = false
    }

    func refreshKeyStatus() {
        claudeHasKey = secureStore.apiKey(for: .claude) != nil
        openAIHasKey = secureStore.apiKey(for: .openAI) != nil
    }

    func binding(for id: HotkeyID) -> HotkeyBinding {
        hotkeyManager.binding(for: id)
    }
}
```

- [ ] **Step 4: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/SettingsViewModelTests 2>&1 | grep -E "(Test Suite|passed|FAIL|error:)"
```

Expected: `Test Suite 'SettingsViewModelTests' passed`

- [ ] **Step 5: Create APIKeysView.swift**

```swift
// Sources/Settings/APIKeysView.swift
import SwiftUI

@MainActor
struct APIKeysView: View {
    @Bindable var viewModel: SettingsViewModel
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section("Claude (Anthropic)") {
                providerRow(
                    label: "API Key",
                    input: $viewModel.claudeKeyInput,
                    hasKey: viewModel.claudeHasKey,
                    placeholder: viewModel.claudeHasKey ? "Key saved — enter new to replace" : "sk-ant-...",
                    onSave: {
                        do { try viewModel.saveClaudeKey() }
                        catch { errorMessage = error.localizedDescription }
                    },
                    onClear: {
                        do { try viewModel.clearClaudeKey() }
                        catch { errorMessage = error.localizedDescription }
                    }
                )
            }

            Section("OpenAI") {
                providerRow(
                    label: "API Key",
                    input: $viewModel.openAIKeyInput,
                    hasKey: viewModel.openAIHasKey,
                    placeholder: viewModel.openAIHasKey ? "Key saved — enter new to replace" : "sk-...",
                    onSave: {
                        do { try viewModel.saveOpenAIKey() }
                        catch { errorMessage = error.localizedDescription }
                    },
                    onClear: {
                        do { try viewModel.clearOpenAIKey() }
                        catch { errorMessage = error.localizedDescription }
                    }
                )
            }

            if let msg = errorMessage {
                Section {
                    Text(msg)
                        .foregroundColor(.red)
                        .font(.caption)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    @ViewBuilder
    private func providerRow(
        label: String,
        input: Binding<String>,
        hasKey: Bool,
        placeholder: String,
        onSave: @escaping () -> Void,
        onClear: @escaping () -> Void
    ) -> some View {
        LabeledContent(label) {
            HStack {
                SecureField(placeholder, text: input)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 280)

                Button("Save") { onSave() }
                    .disabled(input.wrappedValue.isEmpty)

                if hasKey {
                    Button("Clear") { onClear() }
                        .foregroundColor(.red)
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                        .help("Key is saved")
                }
            }
        }
    }
}
```

- [ ] **Step 6: Create HotkeysView.swift**

```swift
// Sources/Settings/HotkeysView.swift
import SwiftUI

@MainActor
struct HotkeysView: View {
    let viewModel: SettingsViewModel

    private struct Row: Identifiable {
        let id: HotkeyID
        let actionName: String
    }

    private let rows: [Row] = [
        Row(id: .aiSummarize,   actionName: "Summarize"),
        Row(id: .aiExplain,     actionName: "Explain"),
        Row(id: .aiFixGrammar,  actionName: "Fix Grammar"),
        Row(id: .aiTranslate,   actionName: "Translate"),
        Row(id: .aiExplainError, actionName: "Explain Error"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Table(rows) {
                TableColumn("Action") { row in
                    Text(row.actionName)
                }
                TableColumn("Shortcut") { row in
                    Text(viewModel.binding(for: row.id).displayString)
                        .font(.system(.body, design: .monospaced))
                }
            }
            .frame(minHeight: 200)

            Text("Trigger: copy text, press shortcut — AI result appears in the notch.")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding([.horizontal, .bottom])
        }
        .padding(.top)
    }
}
```

- [ ] **Step 7: Create SettingsView.swift**

```swift
// Sources/Settings/SettingsView.swift
import SwiftUI

@MainActor
struct SettingsView: View {
    @Bindable var viewModel: SettingsViewModel

    var body: some View {
        TabView {
            APIKeysView(viewModel: viewModel)
                .tabItem { Label("API Keys", systemImage: "key.fill") }

            HotkeysView(viewModel: viewModel)
                .tabItem { Label("Hotkeys", systemImage: "keyboard") }
        }
        .frame(width: 520, height: 360)
    }
}
```

- [ ] **Step 8: Create SettingsWindowController.swift**

```swift
// Sources/Settings/SettingsWindowController.swift
import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private let viewModel: SettingsViewModel

    init(viewModel: SettingsViewModel) {
        self.viewModel = viewModel
    }

    func showWindow() {
        if let w = window {
            NSApp.activate()
            w.makeKeyAndOrderFront(nil)
            return
        }
        let w = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 520, height: 360),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        w.title = "Notch Pro Settings"
        w.contentViewController = NSHostingController(rootView: SettingsView(viewModel: viewModel))
        w.center()
        w.delegate = self
        window = w
        NSApp.activate()
        w.makeKeyAndOrderFront(nil)
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
    }
}
```

- [ ] **Step 9: Build to verify no compile errors**

```bash
xcodebuild build -scheme NotchPro -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 10: Commit**

```bash
git add Sources/Settings/SettingsViewModel.swift \
        Sources/Settings/APIKeysView.swift \
        Sources/Settings/HotkeysView.swift \
        Sources/Settings/SettingsView.swift \
        Sources/Settings/SettingsWindowController.swift \
        Tests/SettingsTests/SettingsViewModelTests.swift
git commit -m "feat: add SettingsViewModel, Settings UI (API Keys + Hotkeys tabs), SettingsWindowController"
```

---

## Task 4: MenuBarController

**Files:**
- Create: `Sources/MenuBar/MenuBarController.swift`

**Interfaces:**
- Consumes: AppKit `NSStatusBar`, `NSStatusItem`, `NSMenu`, `NSMenuItem`
- Produces: `MenuBarController` — `init(onSettings:)`, `setup()`

- [ ] **Step 1: Create MenuBarController.swift**

```swift
// Sources/MenuBar/MenuBarController.swift
import AppKit

@MainActor
final class MenuBarController: NSObject {
    private var statusItem: NSStatusItem?
    private let onSettings: @MainActor () -> Void

    init(onSettings: @escaping @MainActor () -> Void) {
        self.onSettings = onSettings
    }

    func setup() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = NSImage(systemSymbolName: "diamond.fill", accessibilityDescription: "Notch Pro")
        item.button?.toolTip = "Notch Pro"

        let menu = NSMenu()

        let settingsItem = NSMenuItem(title: "Settings…", action: #selector(openSettings), keyEquivalent: ",")
        settingsItem.keyEquivalentModifierMask = .command
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit Notch Pro", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.keyEquivalentModifierMask = .command
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        statusItem = item
    }

    @objc private func openSettings() {
        onSettings()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
```

- [ ] **Step 2: Build**

```bash
xcodebuild build -scheme NotchPro -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Commit**

```bash
git add Sources/MenuBar/MenuBarController.swift
git commit -m "feat: add MenuBarController with status item, Settings menu item, and Quit"
```

---

## Task 5: Wire into main.swift + smoke test

**Files:**
- Modify: `NotchProApp/main.swift`

**Interfaces:**
- Consumes: `HotkeyManager`, `SettingsViewModel`, `SettingsWindowController`, `MenuBarController`, all existing wiring from previous commits

- [ ] **Step 1: Update main.swift**

Replace the entire contents of `NotchProApp/main.swift`:

```swift
// NotchProApp/main.swift
import AppKit
import Observation

@MainActor
final class NotchProApp: NSObject, NSApplicationDelegate {
    private var windowController: NotchWindowController?
    private var displayObserver: DisplayChangeObserver?
    private var aiEngine: AIActionEngine?
    private var nowPlayingMonitor: NowPlayingMonitor?
    private var hotkeyManager: HotkeyManager?
    private var settingsWindowController: SettingsWindowController?
    private var menuBarController: MenuBarController?
    private let bus = EventBus.shared
    private let appState = AppState()
    private var eventTask: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let geometryProvider = NotchGeometryProvider()
        let geometry = geometryProvider.currentGeometry()
        appState.update(geometry: geometry)

        // Widgets
        let mediaWidget = MediaWidget(bus: bus)
        let calendarWidget = CalendarWidget()
        let fileShelfWidget = FileShelfWidget(bus: bus)
        let aiActionWidget = AIActionWidget(bus: bus)

        appState.mediaWidget = mediaWidget
        appState.calendarWidget = calendarWidget
        appState.fileShelfWidget = fileShelfWidget
        appState.aiActionWidget = aiActionWidget

        let registry = WidgetRegistry.shared
        registry.register(mediaWidget)
        registry.register(calendarWidget)
        registry.register(fileShelfWidget)
        registry.register(aiActionWidget)

        // HUD window
        let controller = NotchWindowController(geometry: geometry)
        let hostView = HUDHostView(appState: appState)
        controller.setContentView(hostView)
        controller.show()
        windowController = controller

        // Display change observer
        let observer = DisplayChangeObserver(
            bus: bus,
            geometryProvider: geometryProvider,
            appState: appState
        )
        observer.start()
        displayObserver = observer

        // AI engine
        let engine = AIActionEngine(bus: bus, secureStore: SecureSettingsStore.shared)
        engine.start()
        aiEngine = engine

        // Media monitor
        let monitor = NowPlayingMonitor(bus: bus)
        monitor.start()
        nowPlayingMonitor = monitor

        // Hotkey manager
        let hkManager = HotkeyManager(bus: bus, appState: appState)
        hkManager.start()
        hotkeyManager = hkManager

        // Settings
        let settingsVM = SettingsViewModel(
            secureStore: SecureSettingsStore.shared,
            hotkeyManager: hkManager
        )
        let settingsController = SettingsWindowController(viewModel: settingsVM)
        settingsWindowController = settingsController

        // Menu bar
        let menuBar = MenuBarController(onSettings: { [weak settingsController] in
            settingsController?.showWindow()
        })
        menuBar.setup()
        menuBarController = menuBar

        // Event loop: display reconfiguration
        eventTask = Task { @MainActor in
            for await event in bus.subscribe() {
                if case .displayConfigChanged = event {
                    if case .expanded = appState.hudPresentation {
                        controller.expand(notchGeometry: appState.notchGeometry)
                    } else {
                        controller.update(geometry: appState.notchGeometry)
                    }
                }
            }
        }

        // Resize panel when HUD presentation changes
        observePresentation(controller: controller)
    }

    private func observePresentation(controller: NotchWindowController) {
        withObservationTracking {
            _ = appState.hudPresentation
        } onChange: { [weak self, weak controller] in
            Task { @MainActor [weak self, weak controller] in
                guard let self, let controller else { return }
                self.observePresentation(controller: controller)
                switch self.appState.hudPresentation {
                case .pill:
                    controller.collapse(notchGeometry: self.appState.notchGeometry)
                case .expanded:
                    controller.expand(notchGeometry: self.appState.notchGeometry)
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        eventTask?.cancel()
        hotkeyManager?.stop()
        nowPlayingMonitor?.stop()
        aiEngine?.stop()
        displayObserver?.stop()
        let registry = WidgetRegistry.shared
        registry.unregister(.media)
        registry.unregister(.calendar)
        registry.unregister(.fileShelf)
        registry.unregister(.aiAction)
        windowController?.hide()
    }
}

let app = NSApplication.shared
let delegate = NotchProApp()
app.delegate = delegate
app.run()
```

- [ ] **Step 2: Build**

```bash
xcodebuild build -scheme NotchPro -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Run full test suite**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  2>&1 | grep -E "(Test Suite.*passed|FAIL|error:)"
```

Expected: all test suites pass, zero failures.

- [ ] **Step 4: Run smoke gate**

```bash
bash scripts/build-smoke.sh
```

Expected: exit 0.

- [ ] **Step 5: Commit**

```bash
git add NotchProApp/main.swift
git commit -m "feat: wire HotkeyManager, SettingsWindowController, MenuBarController into app"
```

---

## Self-Review

**Spec coverage check:**
- [x] Global hotkey registration via Carbon `RegisterEventHotKey` — Task 2
- [x] Clipboard read on hotkey fire, publishes `.aiActionRequested` — Task 2 (`handleHotkeyFired`)
- [x] HUD auto-expands to `.aiAction` on hotkey fire — Task 2 (`appState.hudPresentation = .expanded(.aiAction)`)
- [x] `clipboardSnapshot` never logged — Task 2 (`HotkeyManager.swift` comment + no logger call on snapshot)
- [x] Hotkey binding storage in UserDefaults (not Keychain) — Task 2 (`setBinding`/`binding`)
- [x] Settings window: API Keys tab with SecureField + Save/Clear — Task 3 (`APIKeysView`)
- [x] Settings window: Hotkeys tab with read-only binding display — Task 3 (`HotkeysView`)
- [x] `SettingsWindowController` creates window on demand, brings to front if already open — Task 3
- [x] Menu bar item with Settings… and Quit — Task 4
- [x] `⌘,` keyboard equivalent on Settings menu item — Task 4
- [x] All wired into `main.swift` with correct lifecycle (`start()`/`stop()`) — Task 5
- [x] `HotkeyManager.stop()` called in `applicationWillTerminate` — Task 5

**Placeholder scan:** None found.

**Type consistency:**
- `HotkeyBinding.defaultBinding(for:)` used consistently in Task 1, 2, 3 tests
- `HotkeyManager.carbonID(for:)` / `aiActionID(for:)` defined in Task 2 and consumed in Task 2 + 3
- `SettingsViewModel.binding(for:)` delegates to `HotkeyManager.binding(for:)` — consistent
- `SettingsWindowController.showWindow()` called from `MenuBarController` closure — consistent
- `HotkeyManager(bus:appState:defaults:)` — `defaults:` param is `UserDefaults = .standard` so call sites without it work
