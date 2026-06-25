// Sources/Settings/HotkeysView.swift
import SwiftUI

@MainActor
struct HotkeysView: View {
    let viewModel: SettingsViewModel

    private struct Row: Identifiable {
        let id: HotkeyID
        let actionName: String
    }

    private let rows: [Row] = [
        Row(id: .aiSummarize,    actionName: "Summarize"),
        Row(id: .aiExplain,      actionName: "Explain"),
        Row(id: .aiFixGrammar,   actionName: "Fix Grammar"),
        Row(id: .aiTranslate,    actionName: "Translate"),
        Row(id: .aiExplainError, actionName: "Explain Error"),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Table(rows) {
                TableColumn("Action") { row in
                    Text(row.actionName)
                }
                TableColumn("Shortcut") { row in
                    HStack(spacing: 4) {
                        Text(viewModel.binding(for: row.id).displayString)
                            .font(.system(.body, design: .monospaced))
                        if viewModel.hotkeyManager.registrationFailures.contains(row.id) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .foregroundColor(.yellow)
                                .help("Shortcut conflict — another app owns this key combination")
                        }
                    }
                }
            }
            .frame(minHeight: 200)

            Text("Trigger: copy text, press shortcut — AI result appears in the notch.")
                .font(.caption)
                .foregroundColor(.secondary)
                .padding([.horizontal, .bottom])
        }
        .padding(.top)
    }
}
