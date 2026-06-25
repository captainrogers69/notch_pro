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
