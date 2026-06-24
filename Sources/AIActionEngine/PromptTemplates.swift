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
