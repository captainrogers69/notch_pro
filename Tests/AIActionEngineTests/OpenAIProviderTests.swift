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
