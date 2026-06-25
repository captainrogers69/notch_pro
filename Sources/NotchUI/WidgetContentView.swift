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
            if let widget = appState.mediaWidget {
                MediaWidgetView(widget: widget)
            } else {
                EmptyView()
            }
        case .calendar:
            if let widget = appState.calendarWidget {
                CalendarWidgetView(widget: widget)
            } else {
                EmptyView()
            }
        case .fileShelf:
            if let widget = appState.fileShelfWidget {
                FileShelfWidgetView(widget: widget)
            } else {
                EmptyView()
            }
        case .aiAction:
            if let widget = appState.aiActionWidget {
                AIActionWidgetView(widget: widget)
            } else {
                EmptyView()
            }
        case .timer:
            if let widget = appState.timerWidget {
                TimerWidgetView(widget: widget)
            } else {
                EmptyView()
            }
        case .camera, .notifications, .liveActivity:
            EmptyView()
        }
    }
}
