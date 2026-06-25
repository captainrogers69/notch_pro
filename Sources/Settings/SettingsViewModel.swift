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
