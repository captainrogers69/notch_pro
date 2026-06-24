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
