import Foundation
import Carbon.HIToolbox

struct HotkeyBinding: Codable, Equatable, Sendable {
    let keyCode: UInt32
    let modifiers: UInt32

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
        case .aiSummarize:    return HotkeyBinding(keyCode: UInt32(kVK_ANSI_S), modifiers: optCmd)
        case .aiExplain:      return HotkeyBinding(keyCode: UInt32(kVK_ANSI_E), modifiers: optCmd)
        case .aiFixGrammar:   return HotkeyBinding(keyCode: UInt32(kVK_ANSI_G), modifiers: optCmd)
        case .aiTranslate:    return HotkeyBinding(keyCode: UInt32(kVK_ANSI_T), modifiers: optCmd)
        case .aiExplainError: return HotkeyBinding(keyCode: UInt32(kVK_ANSI_X), modifiers: optCmd)
        }
    }
}
