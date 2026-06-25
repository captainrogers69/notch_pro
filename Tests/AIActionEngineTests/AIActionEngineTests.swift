// Tests/AIActionEngineTests/AIActionEngineTests.swift
import XCTest
@testable import NotchPro

struct MockAIProvider: AIProvider {
    let response: String
    func complete(systemPrompt: String, userPrompt: String, apiKey: String) async throws -> String {
        return response
    }
}

struct FailingMockAIProvider: AIProvider {
    let error: AIProviderError
    func complete(systemPrompt: String, userPrompt: String, apiKey: String) async throws -> String {
        throw error
    }
}

@MainActor
final class AIActionEngineTests: XCTestCase {

    private func makeStore() -> SecureSettingsStore {
        SecureSettingsStore(service: "com.notchpro.test.\(UUID().uuidString)")
    }

    // Subscribes to bus, fulfills expectation on first .aiResultReady, returns the result.
    private func captureResult(from bus: EventBus, trigger: () -> Void) async -> AIActionResult? {
        let expectation = XCTestExpectation(description: "aiResultReady")
        var captured: AIActionResult?
        // Subscribe synchronously on MainActor BEFORE trigger() so we don't miss the event.
        let stream = bus.subscribe()
        let listener = Task { @MainActor in
            for await event in stream {
                if case .aiResultReady(_, let result) = event {
                    captured = result
                    expectation.fulfill()
                    return
                }
            }
        }
        // Yield once to let the listener task enter its first await (the stream iteration),
        // so the AsyncStream continuation is ready to receive events before trigger fires.
        await Task.yield()
        trigger()
        await fulfillment(of: [expectation], timeout: 5)
        listener.cancel()
        return captured
    }

    func test_noKeyConfigured_publishesAuthFailure() async {
        let bus = EventBus()
        let engine = AIActionEngine(bus: bus, secureStore: makeStore())
        engine.start()
        defer { engine.stop() }

        let result = await captureResult(from: bus) {
            bus.publish(.aiActionRequested(actionID: .summarize, clipboardSnapshot: "hello world"))
        }
        XCTAssertEqual(result, .failure(.providerAuthFailed))
    }

    func test_emptyClipboard_publishesClipboardEmpty() async {
        let bus = EventBus()
        let store = makeStore()
        try? store.setAPIKey("test-key", for: .claude)
        let engine = AIActionEngine(bus: bus, secureStore: store, providerOverride: MockAIProvider(response: "ignored"))
        engine.start()
        defer { engine.stop() }

        let result = await captureResult(from: bus) {
            bus.publish(.aiActionRequested(actionID: .summarize, clipboardSnapshot: ""))
        }
        XCTAssertEqual(result, .failure(.clipboardEmpty))
    }

    func test_withMockProvider_publishesSuccess() async {
        let bus = EventBus()
        let store = makeStore()
        try? store.setAPIKey("any-key", for: .claude)
        let engine = AIActionEngine(bus: bus, secureStore: store, providerOverride: MockAIProvider(response: "Summary text"))
        engine.start()
        defer { engine.stop() }

        let expectation = XCTestExpectation(description: "result")
        var capturedID: AIActionID?
        var capturedResult: AIActionResult?
        // Subscribe synchronously before yielding/triggering so we don't miss the event.
        let stream = bus.subscribe()
        let listener = Task { @MainActor in
            for await event in stream {
                if case .aiResultReady(let id, let result) = event {
                    capturedID = id
                    capturedResult = result
                    expectation.fulfill()
                    return
                }
            }
        }
        // Yield to let engine's subscription task and our listener enter their await points.
        await Task.yield()
        bus.publish(.aiActionRequested(actionID: .summarize, clipboardSnapshot: "Clipboard content."))
        await fulfillment(of: [expectation], timeout: 5)
        listener.cancel()

        XCTAssertEqual(capturedID, .summarize)
        XCTAssertEqual(capturedResult, .success("Summary text"))
    }

    func test_providerAuthFailed_mapsToAuthFailed() async {
        let bus = EventBus()
        let store = makeStore()
        try? store.setAPIKey("any-key", for: .claude)
        let engine = AIActionEngine(bus: bus, secureStore: store, providerOverride: FailingMockAIProvider(error: .authFailed))
        engine.start()
        defer { engine.stop() }

        let result = await captureResult(from: bus) {
            bus.publish(.aiActionRequested(actionID: .explain, clipboardSnapshot: "some content"))
        }
        XCTAssertEqual(result, .failure(.providerAuthFailed))
    }

    func test_providerRateLimit_mapsToRateLimit() async {
        let bus = EventBus()
        let store = makeStore()
        try? store.setAPIKey("any-key", for: .openAI)
        let engine = AIActionEngine(bus: bus, secureStore: store, providerOverride: FailingMockAIProvider(error: .rateLimit))
        engine.start()
        defer { engine.stop() }

        let result = await captureResult(from: bus) {
            bus.publish(.aiActionRequested(actionID: .fixGrammar, clipboardSnapshot: "fix this."))
        }
        XCTAssertEqual(result, .failure(.providerRateLimit))
    }

    func test_stop_cancelsSubscription_noCrash() async {
        let bus = EventBus()
        let engine = AIActionEngine(bus: bus, secureStore: makeStore())
        engine.start()
        engine.stop()
        bus.publish(.aiActionRequested(actionID: .translate, clipboardSnapshot: "content"))
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertTrue(true)
    }
}
