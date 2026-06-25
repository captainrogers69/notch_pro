import SwiftUI

@MainActor
struct AIActionWidgetView: View {
    let widget: AIActionWidget

    var body: some View {
        Group {
            switch widget.state {
            case .idle:
                Text("Paste text + press hotkey")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.4))

            case .loading(let actionID):
                HStack(spacing: 6) {
                    ProgressView()
                        .scaleEffect(0.6)
                        .tint(.white)
                    Text(actionID.rawValue.capitalized + "…")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.7))
                }

            case .result(_, let text):
                ScrollView {
                    Text(text)
                        .font(.system(size: 10))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

            case .error(_, let error):
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.yellow)
                    Text(errorMessage(for: error))
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.7))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func errorMessage(for error: AIActionError) -> String {
        switch error {
        case .licenseRequired: return "Upgrade to Pro"
        case .networkUnreachable: return "Network error"
        case .providerRateLimit: return "Rate limited — try later"
        case .providerAuthFailed: return "Check API key in Settings"
        case .clipboardEmpty: return "Clipboard is empty"
        case .clipboardAccessDenied: return "Clipboard access denied"
        }
    }
}
