// Sources/AIActionEngine/AIActionEngine.swift
import AppKit
import os

@MainActor
final class AIActionEngine {
    private let bus: EventBus
    private let secureStore: SecureSettingsStore
    // providerOverride allows tests to inject a mock provider without touching Keychain
    private let providerOverride: (any AIProvider)?
    private var subscriptionTask: Task<Void, Never>?
    private let logger = Logger(subsystem: "com.notchpro.app", category: "aiActionEngine")

    init(bus: EventBus, secureStore: SecureSettingsStore, providerOverride: (any AIProvider)? = nil) {
        self.bus = bus
        self.secureStore = secureStore
        self.providerOverride = providerOverride
    }

    func start() {
        guard subscriptionTask == nil else { return }
        subscriptionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for await event in self.bus.subscribe() {
                guard !Task.isCancelled else { return }
                if case let .aiActionRequested(actionID, clipboardSnapshot) = event {
                    await self.handle(actionID: actionID, clipboardSnapshot: clipboardSnapshot)
                }
            }
        }
    }

    func stop() {
        subscriptionTask?.cancel()
        subscriptionTask = nil
    }

    private func handle(actionID: AIActionID, clipboardSnapshot: String) async {
        guard !Task.isCancelled else { return }
        // clipboardSnapshot must never be logged — see production-readiness.md §4.1
        guard !clipboardSnapshot.isEmpty else {
            bus.publish(.aiResultReady(actionID: actionID, result: .failure(.clipboardEmpty)))
            return
        }

        let provider: any AIProvider
        let apiKey: String

        if let override = providerOverride {
            provider = override
            apiKey = "test-override"
        } else if let key = secureStore.apiKey(for: .claude), !key.isEmpty {
            provider = ClaudeProvider()
            apiKey = key
        } else if let key = secureStore.apiKey(for: .openAI), !key.isEmpty {
            provider = OpenAIProvider()
            apiKey = key
        } else {
            bus.publish(.aiResultReady(actionID: actionID, result: .failure(.providerAuthFailed)))
            return
        }

        let systemPrompt = PromptTemplates.systemPrompt(for: actionID)
        let userPrompt = PromptTemplates.userPrompt(for: actionID, content: clipboardSnapshot)

        do {
            let text = try await provider.complete(systemPrompt: systemPrompt, userPrompt: userPrompt, apiKey: apiKey)
            // text (AI response) must never be logged — see production-readiness.md §4.1
            bus.publish(.aiResultReady(actionID: actionID, result: .success(text)))
        } catch let error as AIProviderError {
            let safeDescription: String
            switch error {
            case .authFailed: safeDescription = "provider auth failed"
            case .rateLimit: safeDescription = "provider rate limited"
            case .emptyResponse: safeDescription = "provider returned empty response"
            case .httpError(let code): safeDescription = "provider HTTP error \(code)"
            case .networkError: safeDescription = "provider network error"
            }
            logger.error("AIActionEngine: \(safeDescription)")
            let mapped: AIActionError
            switch error {
            case .authFailed: mapped = .providerAuthFailed
            case .rateLimit: mapped = .providerRateLimit
            case .emptyResponse, .httpError, .networkError: mapped = .networkUnreachable
            }
            bus.publish(.aiResultReady(actionID: actionID, result: .failure(mapped)))
        } catch {
            logger.error("AIActionEngine: unexpected error type")
            bus.publish(.aiResultReady(actionID: actionID, result: .failure(.networkUnreachable)))
        }
    }
}
