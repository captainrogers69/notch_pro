import AppKit
import SwiftUI

@MainActor
final class HUDHostView: NSHostingView<NotchPillView> {
    init(appState: AppState) {
        super.init(rootView: NotchPillView(appState: appState))
        // Required for transparent hosting view on a transparent NSPanel.
        wantsLayer = true
        layer?.backgroundColor = .clear
    }

    required init(rootView: NotchPillView) {
        super.init(rootView: rootView)
        wantsLayer = true
        layer?.backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("use init(appState:)") }

    // Allow the notch-level panel to stay non-activating —
    // acceptsFirstMouse = true lets hover/click work without activating the app.
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
