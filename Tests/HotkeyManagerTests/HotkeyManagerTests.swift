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
        for id in HotkeyID.allCases {
            defaults.removeObject(forKey: "com.notchpro.hotkey.\(id.rawValue)")
        }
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
