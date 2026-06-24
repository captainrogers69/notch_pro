// Sources/AIActionEngine/OpenAIProvider.swift
import Foundation

struct OpenAIProvider: AIProvider, Sendable {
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
