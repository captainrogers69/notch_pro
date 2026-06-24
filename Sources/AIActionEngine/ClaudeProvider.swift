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
