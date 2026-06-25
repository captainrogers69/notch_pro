// Sources/Settings/APIKeysView.swift
import SwiftUI

@MainActor
struct APIKeysView: View {
    @Bindable var viewModel: SettingsViewModel
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section("Claude (Anthropic)") {
                providerRow(
                    label: "API Key",
                    input: $viewModel.claudeKeyInput,
                    hasKey: viewModel.claudeHasKey,
                    placeholder: viewModel.claudeHasKey ? "Key saved — enter new to replace" : "sk-ant-...",
                    onSave: {
                        do { try viewModel.saveClaudeKey() }
                        catch { errorMessage = error.localizedDescription }
                    },
                    onClear: {
                        do { try viewModel.clearClaudeKey() }
                        catch { errorMessage = error.localizedDescription }
                    }
                )
            }

            Section("OpenAI") {
                providerRow(
                    label: "API Key",
                    input: $viewModel.openAIKeyInput,
                    hasKey: viewModel.openAIHasKey,
                    placeholder: viewModel.openAIHasKey ? "Key saved — enter new to replace" : "sk-...",
                    onSave: {
                        do { try viewModel.saveOpenAIKey() }
                        catch { errorMessage = error.localizedDescription }
                    },
                    onClear: {
                        do { try viewModel.clearOpenAIKey() }
                        catch { errorMessage = error.localizedDescription }
                    }
                )
            }

            if let msg = errorMessage {
                Section {
                    Text(msg)
                        .foregroundColor(.red)
                        .font(.caption)
                }
            }
        }
        .formStyle(.grouped)
        .padding()
    }

    @ViewBuilder
    private func providerRow(
        label: String,
        input: Binding<String>,
        hasKey: Bool,
        placeholder: String,
        onSave: @escaping () -> Void,
        onClear: @escaping () -> Void
    ) -> some View {
        LabeledContent(label) {
            HStack {
                SecureField(placeholder, text: input)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 280)

                Button("Save") { onSave() }
                    .disabled(input.wrappedValue.isEmpty)

                if hasKey {
                    Button("Clear") { onClear() }
                        .foregroundColor(.red)
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.green)
                        .help("Key is saved")
                }
            }
        }
    }
}
