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
