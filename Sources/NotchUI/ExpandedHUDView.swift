import SwiftUI

@MainActor
struct ExpandedHUDView: View {
    let appState: AppState
    let onClose: () -> Void
    let onSettings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
            columnsRow
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .clipShape(
            RoundedRectangle(
                cornerRadius: appState.notchGeometry.hasPhysicalNotch ? 0 : 12
            )
        )
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 0) {
            Spacer()
            Button(action: onSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.4))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.4))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, 8)
        }
        .frame(height: 28)
    }

    // MARK: - Columns

    private var columnsRow: some View {
        HStack(spacing: 0) {
            columnContent(for: .media)
            columnDivider
            columnContent(for: .calendar)
            columnDivider
            columnContent(for: .aiAction)
            columnDivider
            columnContent(for: .fileShelf)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func columnContent(for id: WidgetID) -> some View {
        Group {
            switch id {
            case .media:
                if let w = appState.mediaWidget { MediaWidgetView(widget: w) } else { EmptyView() }
            case .calendar:
                if let w = appState.calendarWidget { CalendarWidgetView(widget: w) } else { EmptyView() }
            case .aiAction:
                if let w = appState.aiActionWidget { AIActionWidgetView(widget: w) } else { EmptyView() }
            case .fileShelf:
                if let w = appState.fileShelfWidget { FileShelfWidgetView(widget: w) } else { EmptyView() }
            case .timer:
                if let w = appState.timerWidget { TimerWidgetView(widget: w) } else { EmptyView() }
            case .camera, .notifications, .liveActivity:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var columnDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(width: 1)
            .padding(.vertical, 10)
    }
}
