import AppKit
import SwiftUI

@MainActor
struct AIActionWidgetView: View {
    let widget: AIActionWidget

    var body: some View {
        Group {
            switch widget.state {
            case .idle:
                idleView
            case .loading(let actionID):
                loadingView(actionID: actionID)
            case .result(let actionID, let text):
                resultView(actionID: actionID, text: text)
            case .error(let actionID, let error):
                errorView(actionID: actionID, error: error)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - States

    private var idleView: some View {
        VStack(spacing: 6) {
            Image(systemName: "sparkles")
                .font(.system(size: 20))
                .foregroundColor(.white.opacity(0.2))
            Text("Copy text, then press a hotkey")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.35))
                .multilineTextAlignment(.center)
        }
        .padding(14)
    }

    private func loadingView(actionID: AIActionID) -> some View {
        HStack(spacing: 8) {
            ProgressView()
                .scaleEffect(0.65)
                .tint(.white)
            Text(actionLabel(for: actionID))
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.7))
        }
        .padding(14)
    }

    private func resultView(actionID: AIActionID, text: String) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                Text(text)
                    .font(.system(size: 11))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                    .textSelection(.enabled)
            }
            .frame(maxHeight: .infinity)

            Divider().background(Color.white.opacity(0.08))

            HStack(spacing: 12) {
                Button {
                    widget.resetToIdle()
                } label: {
                    Text("New")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.45))
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 10))
                        Text("Copy")
                            .font(.system(size: 10))
                    }
                    .foregroundColor(.white.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
        }
    }

    private func errorView(actionID: AIActionID, error: AIActionError) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 18))
                .foregroundColor(.yellow.opacity(0.7))
            Text(errorMessage(for: error))
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.65))
                .multilineTextAlignment(.center)
            Button {
                widget.resetToIdle()
            } label: {
                Text("Dismiss")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.4))
            }
            .buttonStyle(.plain)
        }
        .padding(14)
    }

    // MARK: - Helpers

    private func actionLabel(for id: AIActionID) -> String {
        switch id {
        case .summarize:    return "Summarizing…"
        case .explain:      return "Explaining…"
        case .fixGrammar:   return "Fixing grammar…"
        case .translate:    return "Translating…"
        case .explainError: return "Analyzing error…"
        }
    }

    private func errorMessage(for error: AIActionError) -> String {
        switch error {
        case .licenseRequired:       return "Upgrade to Pro to use AI actions"
        case .networkUnreachable:    return "No network connection"
        case .providerRateLimit:     return "Rate limited — try again shortly"
        case .providerAuthFailed:    return "Check API key in Settings"
        case .clipboardEmpty:        return "Nothing on clipboard"
        case .clipboardAccessDenied: return "Clipboard access denied"
        }
    }
}
