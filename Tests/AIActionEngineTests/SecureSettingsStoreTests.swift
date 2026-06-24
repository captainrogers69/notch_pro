// Tests/AIActionEngineTests/SecureSettingsStoreTests.swift
import XCTest
@testable import NotchPro

@MainActor
final class SecureSettingsStoreTests: XCTestCase {
    // Unique service per test run — isolates from production Keychain and other test runs
    private var store: SecureSettingsStore!
    private var testService: String!

    override func setUp() {
        super.setUp()
        testService = "com.notchpro.test.\(UUID().uuidString)"
        store = SecureSettingsStore(service: testService)
    }

    override func tearDown() {
        // Clean up Keychain entries created during the test
        try? store.deleteAPIKey(for: .claude)
        try? store.deleteAPIKey(for: .openAI)
        super.tearDown()
    }

    func test_setAndGet_claudeKey() throws {
        try store.setAPIKey("sk-ant-test123", for: .claude)
        let retrieved = store.apiKey(for: .claude)
        XCTAssertEqual(retrieved, "sk-ant-test123")
    }

    func test_setAndGet_openAIKey() throws {
        try store.setAPIKey("sk-openai-test456", for: .openAI)
        let retrieved = store.apiKey(for: .openAI)
        XCTAssertEqual(retrieved, "sk-openai-test456")
    }

    func test_get_returnsNil_whenNotSet() {
        let retrieved = store.apiKey(for: .claude)
        XCTAssertNil(retrieved)
    }

    func test_set_overwrites_existingKey() throws {
        try store.setAPIKey("old-key", for: .claude)
        try store.setAPIKey("new-key", for: .claude)
        XCTAssertEqual(store.apiKey(for: .claude), "new-key")
    }

    func test_delete_removesKey() throws {
        try store.setAPIKey("to-delete", for: .claude)
        try store.deleteAPIKey(for: .claude)
        XCTAssertNil(store.apiKey(for: .claude))
    }

    func test_delete_nonexistentKey_doesNotThrow() {
        XCTAssertNoThrow(try store.deleteAPIKey(for: .openAI))
    }

    func test_claudeAndOpenAI_storedIndependently() throws {
        try store.setAPIKey("claude-key", for: .claude)
        try store.setAPIKey("openai-key", for: .openAI)
        XCTAssertEqual(store.apiKey(for: .claude), "claude-key")
        XCTAssertEqual(store.apiKey(for: .openAI), "openai-key")
    }
}
