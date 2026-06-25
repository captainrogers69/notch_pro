import SwiftUI

@MainActor
struct WidgetContentView: View {
    let appState: AppState

    var body: some View {
        if case .expanded(let widgetID) = appState.hudPresentation {
            expandedContent(for: widgetID)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func expandedContent(for id: WidgetID) -> some View {
        switch id {
        case .media:
            Text("♫").font(.system(size: 11)).foregroundColor(.white.opacity(0.7))
        case .calendar:
            Text("📅").font(.system(size: 11)).foregroundColor(.white.opacity(0.7))
        case .fileShelf:
            Text("📁").font(.system(size: 11)).foregroundColor(.white.opacity(0.7))
        case .aiAction:
            Text("✦").font(.system(size: 11)).foregroundColor(.white.opacity(0.7))
        case .notifications, .liveActivity:
            EmptyView()
        }
    }
}
