import SwiftUI

private let kTabBarHeight: CGFloat = 36
// Total expanded panel height = 32 (notch) + NotchWindowController.expandedContentHeight
// Widget content zone = expandedContentHeight - kTabBarHeight

@MainActor
struct NotchPillView: View {
    @State private var isHovered = false
    @State private var lastWidget: WidgetID = .media
    let appState: AppState

    var body: some View {
        Group {
            switch appState.hudPresentation {
            case .pill:
                pillContent
            case .expanded(let id):
                expandedContent(widgetID: id)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Pill State

    private var pillContent: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.black)
                .frame(
                    width: isHovered ? 160 : 126,
                    height: isHovered ? 36 : 32
                )
                .animation(.spring(response: 0.2, dampingFraction: 0.75), value: isHovered)

            Image(systemName: "diamond.fill")
                .font(.system(size: 8))
                .foregroundColor(.white.opacity(0.35))
        }
        .onHover { hovering in isHovered = hovering }
        .onTapGesture {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                appState.hudPresentation = .expanded(lastWidget)
            }
        }
    }

    // MARK: - Expanded State

    private func expandedContent(widgetID: WidgetID) -> some View {
        VStack(spacing: 0) {
            // Grip zone — 32px, matches original notch height, tap to collapse
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: 32)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        appState.hudPresentation = .pill
                    }
                }

            // Widget content zone
            WidgetContentView(appState: appState)
                .frame(maxWidth: .infinity)
                .frame(height: NotchWindowController.expandedContentHeight - kTabBarHeight)

            // Tab bar zone
            HUDTabBar(
                currentWidget: widgetID,
                onSelect: { id in
                    lastWidget = id
                    appState.hudPresentation = .expanded(id)
                },
                onClose: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        appState.hudPresentation = .pill
                    }
                }
            )
            .frame(height: kTabBarHeight)
        }
        .background(
            RoundedRectangle(cornerRadius: appState.notchGeometry.hasPhysicalNotch ? 0 : 12)
                .fill(Color.black)
        )
        .frame(
            width: appState.notchGeometry.frame.width,
            height: NotchWindowController.expandedContentHeight + 32
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
