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
