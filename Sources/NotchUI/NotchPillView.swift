import AppKit
import SwiftUI

private let kExpandedNotchHeight: CGFloat = 48   // matches NotchGeometry height from Task 1

@MainActor
struct NotchPillView: View {
    @State private var isHovered = false
    let appState: AppState

    var body: some View {
        Group {
            switch appState.hudPresentation {
            case .pill:
                pillContent
            case .expanded:
                expandedContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Pill State

    private var pillContent: some View {
        ZStack {
            Color.black
            HStack(spacing: 0) {
                albumArtThumbnail
                Spacer()
                if isHovered {
                    pillControls
                } else {
                    MusicVisualizerView(isPlaying: appState.mediaWidget?.currentInfo.isPlaying ?? false)
                }
            }
            .padding(.horizontal, 12)
            .animation(.easeInOut(duration: 0.15), value: isHovered)
        }
        .onHover { hovering in isHovered = hovering }
        .onTapGesture {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                appState.hudPresentation = .expanded(.media)
            }
        }
    }

    @ViewBuilder
    private var albumArtThumbnail: some View {
        if let data = appState.mediaWidget?.currentInfo.artworkData,
           let img = NSImage(data: data) {
            Image(nsImage: img)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 34, height: 34)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        } else {
            Color.clear.frame(width: 34, height: 34)
        }
    }

    private var pillControls: some View {
        HStack(spacing: 6) {
            pillMediaButton("backward.fill") { sendMediaKey(18) }
            pillMediaButton(appState.mediaWidget?.currentInfo.isPlaying == true ? "pause.fill" : "play.fill") { sendMediaKey(16) }
            pillMediaButton("forward.fill") { sendMediaKey(17) }
        }
    }

    private func pillMediaButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 28, height: 28)
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.85))
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Media Key Injection
    // NX_KEYTYPE_PLAY=16, NX_KEYTYPE_NEXT=17, NX_KEYTYPE_PREVIOUS=18
    private func sendMediaKey(_ keyType: Int32) {
        func post(down: Bool) {
            NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: .init(rawValue: down ? 0xa00 : 0xb00),
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: Int((keyType << 16) | (down ? 0xa00 : 0xb00)),
                data2: -1
            )?.cgEvent?.post(tap: .cgAnnotatedSessionEventTap)
        }
        post(down: true)
        post(down: false)
    }

    // MARK: - Expanded State (temporary — Task 3 replaces this)

    private var expandedContent: some View {
        VStack(spacing: 0) {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: kExpandedNotchHeight)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        appState.hudPresentation = .pill
                    }
                }

            WidgetContentView(appState: appState)
                .frame(maxWidth: .infinity)
                .frame(height: NotchWindowController.expandedContentHeight - 36)

            HUDTabBar(
                currentWidget: {
                    if case .expanded(let id) = appState.hudPresentation { return id }
                    return .media
                }(),
                onSelect: { id in appState.hudPresentation = .expanded(id) },
                onClose: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        appState.hudPresentation = .pill
                    }
                }
            )
            .frame(height: 36)
        }
        .background(
            RoundedRectangle(cornerRadius: appState.notchGeometry.hasPhysicalNotch ? 0 : 12)
                .fill(Color.black)
        )
        .frame(
            width: appState.notchGeometry.frame.width,
            height: NotchWindowController.expandedContentHeight + kExpandedNotchHeight
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
