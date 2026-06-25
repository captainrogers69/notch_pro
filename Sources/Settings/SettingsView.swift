// Sources/Settings/SettingsView.swift
import SwiftUI

@MainActor
struct SettingsView: View {
    @Bindable var viewModel: SettingsViewModel

    var body: some View {
        TabView {
            APIKeysView(viewModel: viewModel)
                .tabItem { Label("API Keys", systemImage: "key.fill") }

            HotkeysView(viewModel: viewModel)
                .tabItem { Label("Hotkeys", systemImage: "keyboard") }
        }
        .frame(width: 520, height: 360)
    }
}
