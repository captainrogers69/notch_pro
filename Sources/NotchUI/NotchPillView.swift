import SwiftUI

struct NotchPillView: View {
    @State private var isHovered = false
    let appState: AppState

    private var pillWidth: CGFloat {
        switch appState.hudPresentation {
        case .pill:
            return isHovered ? 160 : 126
        case .expanded:
            return appState.notchGeometry.frame.width
        }
    }

    private var pillHeight: CGFloat {
        switch appState.hudPresentation {
        case .pill: return isHovered ? 36 : 32
        case .expanded: return NotchWindowController.expandedContentHeight
        }
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: appState.notchGeometry.hasPhysicalNotch ? 0 : 12)
                .fill(Color.black)
                .frame(width: pillWidth, height: pillHeight)
                .animation(.spring(response: 0.25, dampingFraction: 0.8), value: appState.hudPresentation)
                .animation(.easeInOut(duration: 0.15), value: isHovered)

            switch appState.hudPresentation {
            case .pill:
                Text("◆")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.4))
            case .expanded:
                WidgetContentView(appState: appState)
                    .frame(width: pillWidth, height: pillHeight)
            }
        }
        .onHover { hovering in
            isHovered = hovering
        }
        .onTapGesture {
            // Expand/collapse — real widget routing added in later plan
            if case .pill = appState.hudPresentation {
                appState.hudPresentation = .expanded(.media)
            } else {
                appState.hudPresentation = .pill
            }
        }
    }
}
