# AIActionEngine Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the AI Quick Actions engine — Keychain-backed API key storage, Claude and OpenAI providers (BYOK), prompt templates for 5 fixed actions, and an orchestrator that subscribes to EventBus `.aiActionRequested` events and publishes `.aiResultReady` results.

**Architecture:** `SecureSettingsStore` wraps Keychain for API key storage; `AIProvider` protocol abstracts Claude/OpenAI over URLSession; `AIActionEngine` orchestrates the clipboard→prompt→provider→bus pipeline. All types (AIActionID, AIActionResult, AIActionError) are already defined as placeholders in `Sources/NotchCore/AppEvent.swift` — this plan adds the implementation files, leaving AppEvent.swift untouched. LicenseManager gating is a stub returning `true` in v1 (real gating is Plan 4).

**Tech Stack:** Swift/Foundation, Security framework (Keychain), URLSession (no third-party HTTP libraries), XCTest with mock URLProtocol

## Global Constraints

- macOS 14.0+, Swift 5.9, SWIFT_STRICT_CONCURRENCY = complete
- API keys stored in Keychain with `kSecAttrAccessibleWhenUnlockedThisDeviceOnly` — NEVER UserDefaults, NEVER iCloud sync
- `clipboardSnapshot` and AI response text MUST NEVER be logged at any level (no Logger, no print, no os_log) — see production-readiness.md §4.1
- No certificate pinning on any network call (AI provider or license server)
- All new classes that access @MainActor types must be @MainActor themselves
- @Observable (NOT ObservableObject/@Published) for any observable classes
- Providers are URLSession-based structs (value types, Sendable)
- No polling — AIActionEngine subscribes to EventBus and is entirely event-driven
- Test isolation: SecureSettingsStore accepts a custom `service:` string in init so tests use a unique Keychain service and don't pollute the production store

---

## File Map

```
Sources/
├── AIActionEngine/
│   ├── AIProviderID.swift          — enum: .claude / .openAI (Task 1)
│   ├── AIProvider.swift            — protocol + AIProviderError (Task 3)
│   ├── PromptTemplates.swift       — static system/user prompts per AIActionID (Task 3)
│   ├── ClaudeProvider.swift        — URLSession impl, Anthropic messages API (Task 4)
│   ├── OpenAIProvider.swift        — URLSession impl, OpenAI chat completions (Task 5)
│   └── AIActionEngine.swift        — orchestrator, EventBus subscriber (Task 6)
├── SettingsStore/
│   └── SecureSettingsStore.swift   — Keychain wrapper for API keys (Task 1)
Tests/
└── AIActionEngineTests/
    ├── SecureSettingsStoreTests.swift   (Task 2)
    ├── PromptTemplatesTests.swift       (Task 3)
    ├── MockURLProtocol.swift            — shared test helper (Task 4)
    ├── ClaudeProviderTests.swift        (Task 4)
    ├── OpenAIProviderTests.swift        (Task 5)
    └── AIActionEngineTests.swift        (Task 6)
NotchProApp/
└── main.swift                      — wire AIActionEngine (Task 7)
```

**AppEvent.swift is NOT modified** — AIActionID, AIActionResult, AIActionError, HotkeyID are already defined there as the canonical types. All new files in this plan reference them directly (same compilation unit).

---

### Task 1: SecureSettingsStore + AIProviderID

**Files:**
- Create: `Sources/AIActionEngine/AIProviderID.swift`
- Create: `Sources/SettingsStore/SecureSettingsStore.swift`

**Interfaces:**
- Produces: `AIProviderID` enum (`.claude`, `.openAI`) — used by Tasks 4, 5, 6
- Produces: `SecureSettingsStore` class — `init(service:)`, `setAPIKey(_:for:)`, `apiKey(for:) -> String?`, `deleteAPIKey(for:)` — used by Tasks 2, 6, 7

- [ ] **Step 1: Create AIProviderID.swift**

```swift
// Sources/AIActionEngine/AIProviderID.swift
import Foundation

enum AIProviderID: String, Sendable, Equatable, CaseIterable {
    case claude = "claude"
    case openAI = "openai"
}
```

- [ ] **Step 2: Create SecureSettingsStore.swift**

```swift
// Sources/SettingsStore/SecureSettingsStore.swift
import Foundation
import Security

enum KeychainError: Error, Equatable {
    case unhandledError(status: OSStatus)
    case dataConversionError
}

@MainActor
final class SecureSettingsStore {
    static let shared = SecureSettingsStore()

    private let service: String

    // `service` param enables test isolation — tests pass a unique UUID-suffixed service string
    init(service: String = "com.notchpro.app.secrets") {
        self.service = service
    }

    func setAPIKey(_ value: String, for provider: AIProviderID) throws {
        let account = provider.rawValue + ".apiKey"
        try set(value, account: account)
    }

    func apiKey(for provider: AIProviderID) -> String? {
        let account = provider.rawValue + ".apiKey"
        return try? get(account: account)
    }

    func deleteAPIKey(for provider: AIProviderID) throws {
        let account = provider.rawValue + ".apiKey"
        try delete(account: account)
    }

    private func set(_ value: String, account: String) throws {
        let data = Data(value.utf8)
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecAttrAccessible: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
            kSecValueData: data
        ]
        SecItemDelete(query as CFDictionary)
        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainError.unhandledError(status: status)
        }
    }

    private func get(account: String) throws -> String? {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account,
            kSecReturnData: true,
            kSecMatchLimit: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else {
            throw KeychainError.unhandledError(status: status)
        }
        guard let data = result as? Data, let string = String(data: data, encoding: .utf8) else {
            throw KeychainError.dataConversionError
        }
        return string
    }

    private func delete(account: String) throws {
        let query: [CFString: Any] = [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unhandledError(status: status)
        }
    }
}
```

- [ ] **Step 3: Run xcodegen to pick up new directories**

```bash
cd /Users/captainrogers69/Downloads/notch_pro
xcodegen generate
```

Expected: `✅ Spec validated` (no error)

- [ ] **Step 4: Verify build**

```bash
xcodebuild -scheme NotchPro -configuration Debug build CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO 2>&1 | grep -E "(BUILD SUCCEEDED|BUILD FAILED|error:)"
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 5: Commit**

```bash
git add Sources/AIActionEngine/AIProviderID.swift Sources/SettingsStore/SecureSettingsStore.swift NotchPro.xcodeproj/project.pbxproj
git commit -m "feat: add AIProviderID enum and SecureSettingsStore (Keychain-backed API key storage)"
```

---

### Task 2: SecureSettingsStore tests

**Files:**
- Create: `Tests/AIActionEngineTests/SecureSettingsStoreTests.swift`

**Interfaces:**
- Consumes: `SecureSettingsStore(service:)`, `setAPIKey(_:for:)`, `apiKey(for:)`, `deleteAPIKey(for:)`, `AIProviderID`

- [ ] **Step 1: Create test file**

```swift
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
```

- [ ] **Step 2: Run xcodegen (picks up new Tests/AIActionEngineTests/ directory)**

```bash
xcodegen generate
```

Expected: `✅ Spec validated`

- [ ] **Step 3: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' -only-testing:NotchProTests/SecureSettingsStoreTests 2>&1 | grep -E "(Test Suite|PASS|FAIL|error:)"
```

Expected: all 7 SecureSettingsStoreTests pass

- [ ] **Step 4: Commit**

```bash
git add Tests/AIActionEngineTests/SecureSettingsStoreTests.swift NotchPro.xcodeproj/project.pbxproj
git commit -m "test: add SecureSettingsStore Keychain tests (7 tests)"
```

---

### Task 3: AIProvider protocol + PromptTemplates

**Files:**
- Create: `Sources/AIActionEngine/AIProvider.swift`
- Create: `Sources/AIActionEngine/PromptTemplates.swift`
- Create: `Tests/AIActionEngineTests/PromptTemplatesTests.swift`

**Interfaces:**
- Produces: `AIProvider` protocol — `func complete(systemPrompt:userPrompt:apiKey:) async throws -> String` — used by Tasks 4, 5, 6
- Produces: `AIProviderError` enum — `.authFailed`, `.rateLimit`, `.emptyResponse`, `.httpError(statusCode:)`, `.networkError(URLError)` — used by Tasks 4, 5, 6
- Produces: `PromptTemplates.systemPrompt(for:)` and `PromptTemplates.userPrompt(for:content:)` — used by Task 6

- [ ] **Step 1: Create AIProvider.swift**

```swift
// Sources/AIActionEngine/AIProvider.swift
import Foundation

protocol AIProvider: Sendable {
    func complete(systemPrompt: String, userPrompt: String, apiKey: String) async throws -> String
}

enum AIProviderError: Error {
    case authFailed
    case rateLimit
    case emptyResponse
    case httpError(statusCode: Int)
    case networkError(URLError)
}

extension AIProviderError: Equatable {
    static func == (lhs: AIProviderError, rhs: AIProviderError) -> Bool {
        switch (lhs, rhs) {
        case (.authFailed, .authFailed): return true
        case (.rateLimit, .rateLimit): return true
        case (.emptyResponse, .emptyResponse): return true
        case (.httpError(let a), .httpError(let b)): return a == b
        case (.networkError(let a), .networkError(let b)): return a.code == b.code
        default: return false
        }
    }
}
```

- [ ] **Step 2: Create PromptTemplates.swift**

```swift
// Sources/AIActionEngine/PromptTemplates.swift
import Foundation

// AIActionID is defined in Sources/NotchCore/AppEvent.swift
enum PromptTemplates {
    static func systemPrompt(for action: AIActionID) -> String {
        switch action {
        case .summarize:
            return "You are a helpful assistant. Summarize the provided text in 2-3 clear sentences. Return only the summary, no preamble or explanation."
        case .explain:
            return "You are a helpful assistant. Explain the provided text in simple, plain language that anyone can understand. Return only the explanation, no preamble."
        case .fixGrammar:
            return "You are a professional editor. Fix all grammar, spelling, and punctuation errors in the provided text. Return only the corrected text with no explanation, no preamble, and no commentary."
        case .translate:
            return "You are a professional translator. Translate the provided text to English. If the text is already in English, translate it to Spanish. Return only the translated text, no preamble."
        case .explainError:
            return "You are a senior software engineer. Analyze the provided error message or stack trace. In 2-3 sentences, explain what went wrong and suggest a likely fix. Be concise and direct."
        }
    }

    static func userPrompt(for action: AIActionID, content: String) -> String {
        // The clipboard content is passed as the user message verbatim.
        // No wrapping — the system prompt sets the task, user prompt is the raw content.
        return content
    }
}
```

- [ ] **Step 3: Create PromptTemplatesTests.swift**

```swift
// Tests/AIActionEngineTests/PromptTemplatesTests.swift
import XCTest
@testable import NotchPro

final class PromptTemplatesTests: XCTestCase {

    func test_systemPrompt_summarize_containsSummarize() {
        let prompt = PromptTemplates.systemPrompt(for: .summarize)
        XCTAssertTrue(prompt.lowercased().contains("summarize"))
    }

    func test_systemPrompt_fixGrammar_containsFix() {
        let prompt = PromptTemplates.systemPrompt(for: .fixGrammar)
        XCTAssertTrue(prompt.lowercased().contains("fix") || prompt.lowercased().contains("grammar"))
    }

    func test_systemPrompt_translate_containsTranslate() {
        let prompt = PromptTemplates.systemPrompt(for: .translate)
        XCTAssertTrue(prompt.lowercased().contains("translat"))
    }

    func test_systemPrompt_explain_containsExplain() {
        let prompt = PromptTemplates.systemPrompt(for: .explain)
        XCTAssertTrue(prompt.lowercased().contains("explain"))
    }

    func test_systemPrompt_explainError_containsError() {
        let prompt = PromptTemplates.systemPrompt(for: .explainError)
        XCTAssertTrue(prompt.lowercased().contains("error") || prompt.lowercased().contains("stack trace"))
    }

    func test_userPrompt_returnsContentVerbatim() {
        let content = "Hello, this is clipboard content."
        let prompt = PromptTemplates.userPrompt(for: .summarize, content: content)
        XCTAssertEqual(prompt, content)
    }

    func test_allActions_haveNonEmptySystemPrompt() {
        for action in AIActionID.allCases {
            let prompt = PromptTemplates.systemPrompt(for: action)
            XCTAssertFalse(prompt.isEmpty, "System prompt for \(action) is empty")
        }
    }
}
```

Note: `AIActionID` needs `CaseIterable` for the last test. It's defined in `AppEvent.swift`. Add `: CaseIterable` to the existing declaration there if it's missing.

Check `Sources/NotchCore/AppEvent.swift` line 31: `enum AIActionID: String, Sendable, Equatable`. If `CaseIterable` is absent, add it now:

```swift
enum AIActionID: String, Sendable, Equatable, CaseIterable {
    case summarize
    case explain
    case fixGrammar
    case translate
    case explainError
}
```

- [ ] **Step 4: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' -only-testing:NotchProTests/PromptTemplatesTests 2>&1 | grep -E "(Test Suite|PASS|FAIL|error:)"
```

Expected: all 7 PromptTemplatesTests pass

- [ ] **Step 5: Commit**

```bash
git add Sources/AIActionEngine/AIProvider.swift Sources/AIActionEngine/PromptTemplates.swift Tests/AIActionEngineTests/PromptTemplatesTests.swift Sources/NotchCore/AppEvent.swift
git commit -m "feat: add AIProvider protocol, AIProviderError, PromptTemplates (5 actions)"
```

---

### Task 4: ClaudeProvider + tests

**Files:**
- Create: `Sources/AIActionEngine/ClaudeProvider.swift`
- Create: `Tests/AIActionEngineTests/MockURLProtocol.swift`
- Create: `Tests/AIActionEngineTests/ClaudeProviderTests.swift`

**Interfaces:**
- Consumes: `AIProvider` protocol, `AIProviderError` (Task 3)
- Produces: `ClaudeProvider` struct — `init(urlSession:model:)`, conforms to `AIProvider` — used by Task 6

- [ ] **Step 1: Create ClaudeProvider.swift**

```swift
// Sources/AIActionEngine/ClaudeProvider.swift
import Foundation

struct ClaudeProvider: AIProvider {
    let urlSession: URLSession
    let model: String

    init(urlSession: URLSession = .shared, model: String = "claude-haiku-4-5-20251001") {
        self.urlSession = urlSession
        self.model = model
    }

    func complete(systemPrompt: String, userPrompt: String, apiKey: String) async throws -> String {
        let url = URL(string: "https://api.anthropic.com/v1/messages")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")

        let body: [String: Any] = [
            "model": model,
            "max_tokens": 1024,
            "system": systemPrompt,
            "messages": [["role": "user", "content": userPrompt]]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await urlSession.data(for: request)
        } catch let urlError as URLError {
            throw AIProviderError.networkError(urlError)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AIProviderError.networkError(URLError(.badServerResponse))
        }

        switch http.statusCode {
        case 200: break
        case 401: throw AIProviderError.authFailed
        case 429: throw AIProviderError.rateLimit
        default: throw AIProviderError.httpError(statusCode: http.statusCode)
        }

        struct Response: Decodable {
            struct Content: Decodable { let type: String; let text: String }
            let content: [Content]
        }

        let decoded = try JSONDecoder().decode(Response.self, from: data)
        guard let first = decoded.content.first(where: { $0.type == "text" }) else {
            throw AIProviderError.emptyResponse
        }
        return first.text
    }
}
```

- [ ] **Step 2: Create MockURLProtocol.swift (shared test helper)**

```swift
// Tests/AIActionEngineTests/MockURLProtocol.swift
import Foundation

final class MockURLProtocol: URLProtocol {
    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let handler = MockURLProtocol.requestHandler else {
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
            return
        }
        do {
            let (response, data) = try handler(request)
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: data)
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}

func makeMockSession() -> URLSession {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [MockURLProtocol.self]
    return URLSession(configuration: config)
}
```

- [ ] **Step 3: Create ClaudeProviderTests.swift**

```swift
// Tests/AIActionEngineTests/ClaudeProviderTests.swift
import XCTest
@testable import NotchPro

@MainActor
final class ClaudeProviderTests: XCTestCase {

    private let successBody = """
    {"content":[{"type":"text","text":"This is a summary."}],"model":"claude-haiku-4-5-20251001","role":"assistant","stop_reason":"end_turn","usage":{"input_tokens":10,"output_tokens":10}}
    """

    func test_complete_parsesTextFromSuccessResponse() async throws {
        MockURLProtocol.requestHandler = { request in
            let r = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (r, Data(self.successBody.utf8))
        }
        let provider = ClaudeProvider(urlSession: makeMockSession())
        let result = try await provider.complete(systemPrompt: "Summarize.", userPrompt: "Hello.", apiKey: "test-key")
        XCTAssertEqual(result, "This is a summary.")
    }

    func test_complete_throws_authFailed_on401() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!, Data())
        }
        let provider = ClaudeProvider(urlSession: makeMockSession())
        do {
            _ = try await provider.complete(systemPrompt: "", userPrompt: "", apiKey: "bad")
            XCTFail("Expected throw")
        } catch let error as AIProviderError {
            XCTAssertEqual(error, .authFailed)
        }
    }

    func test_complete_throws_rateLimit_on429() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 429, httpVersion: nil, headerFields: nil)!, Data())
        }
        let provider = ClaudeProvider(urlSession: makeMockSession())
        do {
            _ = try await provider.complete(systemPrompt: "", userPrompt: "", apiKey: "key")
            XCTFail("Expected throw")
        } catch let error as AIProviderError {
            XCTAssertEqual(error, .rateLimit)
        }
    }

    func test_complete_throws_httpError_onOtherStatus() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 500, httpVersion: nil, headerFields: nil)!, Data())
        }
        let provider = ClaudeProvider(urlSession: makeMockSession())
        do {
            _ = try await provider.complete(systemPrompt: "", userPrompt: "", apiKey: "key")
            XCTFail("Expected throw")
        } catch let error as AIProviderError {
            XCTAssertEqual(error, .httpError(statusCode: 500))
        }
    }

    func test_complete_setsApiKeyHeader() async throws {
        var captured: URLRequest?
        MockURLProtocol.requestHandler = { request in
            captured = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(self.successBody.utf8))
        }
        let provider = ClaudeProvider(urlSession: makeMockSession())
        _ = try await provider.complete(systemPrompt: "s", userPrompt: "u", apiKey: "my-claude-key")
        XCTAssertEqual(captured?.value(forHTTPHeaderField: "x-api-key"), "my-claude-key")
    }

    func test_complete_setsAnthropicVersionHeader() async throws {
        var captured: URLRequest?
        MockURLProtocol.requestHandler = { request in
            captured = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(self.successBody.utf8))
        }
        let provider = ClaudeProvider(urlSession: makeMockSession())
        _ = try await provider.complete(systemPrompt: "s", userPrompt: "u", apiKey: "key")
        XCTAssertEqual(captured?.value(forHTTPHeaderField: "anthropic-version"), "2023-06-01")
    }

    func test_complete_usesPostMethod() async throws {
        var captured: URLRequest?
        MockURLProtocol.requestHandler = { request in
            captured = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(self.successBody.utf8))
        }
        let provider = ClaudeProvider(urlSession: makeMockSession())
        _ = try await provider.complete(systemPrompt: "s", userPrompt: "u", apiKey: "key")
        XCTAssertEqual(captured?.httpMethod, "POST")
    }
}
```

- [ ] **Step 4: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' -only-testing:NotchProTests/ClaudeProviderTests 2>&1 | grep -E "(Test Suite|PASS|FAIL|error:)"
```

Expected: all 6 ClaudeProviderTests pass

- [ ] **Step 5: Commit**

```bash
git add Sources/AIActionEngine/ClaudeProvider.swift Tests/AIActionEngineTests/MockURLProtocol.swift Tests/AIActionEngineTests/ClaudeProviderTests.swift
git commit -m "feat: add ClaudeProvider (Anthropic messages API, 6 tests)"
```

---

### Task 5: OpenAIProvider + tests

**Files:**
- Create: `Sources/AIActionEngine/OpenAIProvider.swift`
- Create: `Tests/AIActionEngineTests/OpenAIProviderTests.swift`

**Interfaces:**
- Consumes: `AIProvider` protocol, `AIProviderError` (Task 3), `makeMockSession()` / `MockURLProtocol` (Task 4)
- Produces: `OpenAIProvider` struct — `init(urlSession:model:)`, conforms to `AIProvider` — used by Task 6

- [ ] **Step 1: Create OpenAIProvider.swift**

```swift
// Sources/AIActionEngine/OpenAIProvider.swift
import Foundation

struct OpenAIProvider: AIProvider {
    let urlSession: URLSession
    let model: String

    init(urlSession: URLSession = .shared, model: String = "gpt-4o-mini") {
        self.urlSession = urlSession
        self.model = model
    }

    func complete(systemPrompt: String, userPrompt: String, apiKey: String) async throws -> String {
        let url = URL(string: "https://api.openai.com/v1/chat/completions")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")

        let body: [String: Any] = [
            "model": model,
            "max_tokens": 1024,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user", "content": userPrompt]
            ]
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await urlSession.data(for: request)
        } catch let urlError as URLError {
            throw AIProviderError.networkError(urlError)
        }

        guard let http = response as? HTTPURLResponse else {
            throw AIProviderError.networkError(URLError(.badServerResponse))
        }

        switch http.statusCode {
        case 200: break
        case 401: throw AIProviderError.authFailed
        case 429: throw AIProviderError.rateLimit
        default: throw AIProviderError.httpError(statusCode: http.statusCode)
        }

        struct Response: Decodable {
            struct Choice: Decodable {
                struct Message: Decodable { let content: String }
                let message: Message
            }
            let choices: [Choice]
        }

        let decoded = try JSONDecoder().decode(Response.self, from: data)
        guard let first = decoded.choices.first else {
            throw AIProviderError.emptyResponse
        }
        return first.message.content
    }
}
```

- [ ] **Step 2: Create OpenAIProviderTests.swift**

```swift
// Tests/AIActionEngineTests/OpenAIProviderTests.swift
import XCTest
@testable import NotchPro

@MainActor
final class OpenAIProviderTests: XCTestCase {

    private let successBody = """
    {"choices":[{"message":{"role":"assistant","content":"Explained simply."},"finish_reason":"stop","index":0}],"model":"gpt-4o-mini"}
    """

    func test_complete_parsesContentFromSuccessResponse() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(self.successBody.utf8))
        }
        let provider = OpenAIProvider(urlSession: makeMockSession())
        let result = try await provider.complete(systemPrompt: "Explain.", userPrompt: "Hello.", apiKey: "sk-test")
        XCTAssertEqual(result, "Explained simply.")
    }

    func test_complete_throws_authFailed_on401() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!, Data())
        }
        let provider = OpenAIProvider(urlSession: makeMockSession())
        do {
            _ = try await provider.complete(systemPrompt: "", userPrompt: "", apiKey: "bad")
            XCTFail("Expected throw")
        } catch let error as AIProviderError {
            XCTAssertEqual(error, .authFailed)
        }
    }

    func test_complete_throws_rateLimit_on429() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 429, httpVersion: nil, headerFields: nil)!, Data())
        }
        let provider = OpenAIProvider(urlSession: makeMockSession())
        do {
            _ = try await provider.complete(systemPrompt: "", userPrompt: "", apiKey: "key")
            XCTFail("Expected throw")
        } catch let error as AIProviderError {
            XCTAssertEqual(error, .rateLimit)
        }
    }

    func test_complete_setsBearerAuthHeader() async throws {
        var captured: URLRequest?
        MockURLProtocol.requestHandler = { request in
            captured = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(self.successBody.utf8))
        }
        let provider = OpenAIProvider(urlSession: makeMockSession())
        _ = try await provider.complete(systemPrompt: "s", userPrompt: "u", apiKey: "sk-mykey")
        XCTAssertEqual(captured?.value(forHTTPHeaderField: "Authorization"), "Bearer sk-mykey")
    }

    func test_complete_usesPostMethod() async throws {
        var captured: URLRequest?
        MockURLProtocol.requestHandler = { request in
            captured = request
            return (HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, Data(self.successBody.utf8))
        }
        let provider = OpenAIProvider(urlSession: makeMockSession())
        _ = try await provider.complete(systemPrompt: "s", userPrompt: "u", apiKey: "key")
        XCTAssertEqual(captured?.httpMethod, "POST")
    }

    func test_complete_throws_httpError_onOtherStatus() async throws {
        MockURLProtocol.requestHandler = { request in
            (HTTPURLResponse(url: request.url!, statusCode: 503, httpVersion: nil, headerFields: nil)!, Data())
        }
        let provider = OpenAIProvider(urlSession: makeMockSession())
        do {
            _ = try await provider.complete(systemPrompt: "", userPrompt: "", apiKey: "key")
            XCTFail("Expected throw")
        } catch let error as AIProviderError {
            XCTAssertEqual(error, .httpError(statusCode: 503))
        }
    }
}
```

- [ ] **Step 3: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' -only-testing:NotchProTests/OpenAIProviderTests 2>&1 | grep -E "(Test Suite|PASS|FAIL|error:)"
```

Expected: all 6 OpenAIProviderTests pass

- [ ] **Step 4: Commit**

```bash
git add Sources/AIActionEngine/OpenAIProvider.swift Tests/AIActionEngineTests/OpenAIProviderTests.swift
git commit -m "feat: add OpenAIProvider (chat completions API, 6 tests)"
```

---

### Task 6: AIActionEngine orchestrator + tests

**Files:**
- Create: `Sources/AIActionEngine/AIActionEngine.swift`
- Create: `Tests/AIActionEngineTests/AIActionEngineTests.swift`

**Interfaces:**
- Consumes: `EventBus` (Sources/NotchCore/EventBus.swift), `SecureSettingsStore` (Task 1), `AIProvider` (Task 3), `ClaudeProvider` (Task 4), `OpenAIProvider` (Task 5), `AIActionID`, `AIActionResult`, `AIActionError` (AppEvent.swift)
- Produces: `AIActionEngine` — `init(bus:secureStore:providerOverride:)`, `start()`, `stop()` — used by Task 7

- [ ] **Step 1: Create AIActionEngine.swift**

```swift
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
        subscriptionTask = Task { [weak self] in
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
            logger.error("AIActionEngine: provider error category: \(String(describing: error))")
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
```

- [ ] **Step 2: Create AIActionEngineTests.swift**

```swift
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
        let listener = Task { @MainActor in
            for await event in bus.subscribe() {
                if case .aiResultReady(_, let result) = event {
                    captured = result
                    expectation.fulfill()
                    return
                }
            }
        }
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
        let listener = Task { @MainActor in
            for await event in bus.subscribe() {
                if case .aiResultReady(let id, let result) = event {
                    capturedID = id
                    capturedResult = result
                    expectation.fulfill()
                    return
                }
            }
        }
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
```

- [ ] **Step 3: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' -only-testing:NotchProTests/AIActionEngineTests 2>&1 | grep -E "(Test Suite|PASS|FAIL|error:)"
```

Expected: all 6 AIActionEngineTests pass

- [ ] **Step 4: Run full test suite to confirm nothing regressed**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' 2>&1 | grep -E "(Test Suite.*passed|FAIL|error:)"
```

Expected: all test suites pass (prior 18 + new ~26 = ~44 total)

- [ ] **Step 5: Commit**

```bash
git add Sources/AIActionEngine/AIActionEngine.swift Tests/AIActionEngineTests/AIActionEngineTests.swift
git commit -m "feat: add AIActionEngine orchestrator — EventBus subscription, provider routing, result publishing (6 tests)"
```

---

### Task 7: Wire AIActionEngine into composition root

**Files:**
- Modify: `NotchProApp/main.swift`

**Interfaces:**
- Consumes: `AIActionEngine(bus:secureStore:)`, `SecureSettingsStore.shared`, `EventBus.shared` (all defined in prior tasks)

The current `main.swift` already has all other modules wired. This task adds `AIActionEngine` to the dependency graph in `applicationDidFinishLaunching` and shuts it down in `applicationWillTerminate`.

- [ ] **Step 1: Read the current main.swift before editing**

```bash
cat /Users/captainrogers69/Downloads/notch_pro/NotchProApp/main.swift
```

- [ ] **Step 2: Add private var aiEngine to the class properties (after existing vars)**

Add `private var aiEngine: AIActionEngine?` alongside the existing `windowController`, `displayObserver`, `eventTask` private vars.

- [ ] **Step 3: Wire AIActionEngine in applicationDidFinishLaunching (after observer.start())**

Add immediately after `observer.start()` and before the `eventTask = Task { ... }` block:

```swift
let engine = AIActionEngine(bus: bus, secureStore: SecureSettingsStore.shared)
engine.start()
aiEngine = engine
```

- [ ] **Step 4: Stop engine in applicationWillTerminate (before displayObserver?.stop())**

Add as the second line of `applicationWillTerminate` (after `eventTask?.cancel()`):

```swift
aiEngine?.stop()
```

The complete `main.swift` after edits:

```swift
import AppKit

final class NotchProApp: NSObject, NSApplicationDelegate {
    private var windowController: NotchWindowController?
    private var displayObserver: DisplayChangeObserver?
    private var aiEngine: AIActionEngine?
    private let bus = EventBus.shared
    private let appState = AppState()
    private var eventTask: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let geometryProvider = NotchGeometryProvider()
        let geometry = geometryProvider.currentGeometry()

        appState.update(geometry: geometry)

        let controller = NotchWindowController(geometry: geometry)
        let hostView = HUDHostView(appState: appState)
        controller.setContentView(hostView)
        controller.show()
        windowController = controller

        let observer = DisplayChangeObserver(
            bus: bus,
            geometryProvider: geometryProvider,
            appState: appState
        )
        observer.start()
        displayObserver = observer

        let engine = AIActionEngine(bus: bus, secureStore: SecureSettingsStore.shared)
        engine.start()
        aiEngine = engine

        eventTask = Task { @MainActor in
            for await event in bus.subscribe() {
                if case .displayConfigChanged = event {
                    controller.update(geometry: appState.notchGeometry)
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        eventTask?.cancel()
        aiEngine?.stop()
        displayObserver?.stop()
        windowController?.hide()
    }
}

let app = NSApplication.shared
let delegate = NotchProApp()
app.delegate = delegate
app.run()
```

- [ ] **Step 5: Build**

```bash
xcodebuild -scheme NotchPro -configuration Debug build CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO 2>&1 | grep -E "(BUILD SUCCEEDED|BUILD FAILED|error:)"
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 6: Run full test suite**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' 2>&1 | grep -E "(Test Suite.*passed|FAIL|error:)"
```

Expected: all test suites pass

- [ ] **Step 7: Run smoke gate**

```bash
bash scripts/build-smoke.sh
```

Expected: exits 0

- [ ] **Step 8: Commit**

```bash
git add NotchProApp/main.swift
git commit -m "feat: wire AIActionEngine into composition root"
```
