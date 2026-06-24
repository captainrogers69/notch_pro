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
