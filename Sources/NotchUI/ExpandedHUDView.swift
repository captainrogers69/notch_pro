import AppKit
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
            UnevenRoundedRectangle(
                topLeadingRadius: appState.notchGeometry.hasPhysicalNotch ? 0 : 16,
                bottomLeadingRadius: 16,
                bottomTrailingRadius: 16,
                topTrailingRadius: appState.notchGeometry.hasPhysicalNotch ? 0 : 16,
                style: .continuous
            )
        )
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 0) {
            // Left: widget category tab icons
            tabIconsGroup
            Spacer()
            // Right: CTA buttons + gear + close
            ctaButtons
            topBarButton("gearshape", action: onSettings)
            topBarButton("xmark", weight: .semibold, action: onClose)
                .padding(.trailing, 6)
        }
        .frame(height: 28)
        .padding(.leading, 8)
    }

    private var tabIconsGroup: some View {
        HStack(spacing: 0) {
            tabIcon("house.fill")
            tabIcon("headphones")
            tabIcon("gamecontroller.fill")
            tabIcon("doc.on.clipboard.fill")
        }
    }

    private func tabIcon(_ icon: String) -> some View {
        Image(systemName: icon)
            .font(.system(size: 11))
            .foregroundColor(.white.opacity(0.45))
            .frame(width: 28, height: 28)
    }

    private var ctaButtons: some View {
        HStack(spacing: 6) {
            ctaButton(
                title: "Rate App ❤️",
                gradient: [Color(red: 0.65, green: 0.35, blue: 0.9), Color(red: 0.8, green: 0.3, blue: 0.7)]
            ) {
                if let url = URL(string: "https://notchpro.app") {
                    NSWorkspace.shared.open(url)
                }
            }
            ctaButton(
                title: "Explore Premium",
                gradient: [Color(red: 0.95, green: 0.45, blue: 0.55), Color(red: 0.9, green: 0.35, blue: 0.75)]
            ) {
                onSettings()
            }
        }
        .padding(.trailing, 8)
    }

    private func ctaButton(title: String, gradient: [Color], action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    LinearGradient(
                        colors: gradient,
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .clipShape(Capsule())
                )
        }
        .buttonStyle(.plain)
    }

    private func topBarButton(_ icon: String, weight: Font.Weight = .regular, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: weight))
                .foregroundColor(.white.opacity(0.4))
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
            columnContent(for: .timer)
            columnDivider
            columnContent(for: .camera)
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
            case .timer:
                if let w = appState.timerWidget { TimerWidgetView(widget: w) } else { EmptyView() }
            case .camera:
                if let w = appState.cameraWidget { CameraWidgetView(widget: w) } else { EmptyView() }
            case .fileShelf, .notifications, .liveActivity:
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
