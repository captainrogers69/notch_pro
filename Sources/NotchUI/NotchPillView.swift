import SwiftUI

struct NotchPillView: View {
    @State private var isHovered = false
    let appState: AppState

    private var pillWidth: CGFloat {
        switch appState.hudPresentation {
        case .pill:
            return isHovered ? 220 : appState.notchGeometry.frame.width
        case .expanded:
            return 360
        }
    }

    private var pillHeight: CGFloat {
        switch appState.hudPresentation {
        case .pill:
            return isHovered ? 36 : 32
        case .expanded:
            return 120
        }
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: appState.notchGeometry.hasPhysicalNotch ? 0 : 12)
                .fill(Color.black)
                .frame(width: pillWidth, height: pillHeight)
                .animation(.spring(response: 0.25, dampingFraction: 0.8), value: appState.hudPresentation)
                .animation(.easeInOut(duration: 0.15), value: isHovered)

            // Placeholder content — replaced by real widget views in WidgetKit plan
            if case .pill = appState.hudPresentation {
                Text("◆")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.4))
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
