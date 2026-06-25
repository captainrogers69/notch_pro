import AppKit
import SwiftUI

@MainActor
struct MediaWidgetView: View {
    let widget: MediaWidget
    // Local position offset for live scrubbing while playing
    @State private var lastInfo: NowPlayingInfo = .empty
    @State private var localPosition: TimeInterval = 0

    var body: some View {
        HStack(spacing: 10) {
            artworkView
            trackInfoAndControls
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .onChange(of: widget.currentInfo) { _, info in
            lastInfo = info
            localPosition = info.playbackPosition
        }
        .onAppear {
            lastInfo = widget.currentInfo
            localPosition = widget.currentInfo.playbackPosition
        }
        // Increment local position every second while playing
        .onReceive(
            Timer.publish(every: 1, on: .main, in: .common).autoconnect()
        ) { _ in
            guard widget.currentInfo.isPlaying,
                  widget.currentInfo.duration > 0,
                  localPosition < widget.currentInfo.duration
            else { return }
            localPosition += 1
        }
    }

    // MARK: - Artwork

    @ViewBuilder
    private var artworkView: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let data = widget.currentInfo.artworkData,
                   let nsImage = NSImage(data: data) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.white.opacity(0.07))
                        .overlay(
                            Image(systemName: "music.note")
                                .font(.system(size: 28))
                                .foregroundColor(.white.opacity(0.2))
                        )
                }
            }
            .frame(width: 80, height: 80)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            // Source app badge (bottom-right corner of artwork)
            if let sourceApp = widget.currentInfo.sourceApp,
               let appIcon = runningAppIcon(bundleID: sourceApp) {
                Image(nsImage: appIcon)
                    .resizable()
                    .frame(width: 18, height: 18)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .offset(x: 4, y: 4)
            }
        }
    }

    // MARK: - Track Info + Controls

    private var trackInfoAndControls: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(widget.currentInfo.title.isEmpty ? "Not Playing" : widget.currentInfo.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(1)

            Text(widget.currentInfo.artist.isEmpty ? " " : widget.currentInfo.artist)
                .font(.system(size: 11))
                .foregroundColor(Color(red: 0.85, green: 0.55, blue: 0.35))  // warm orange
                .lineLimit(1)

            progressBar
                .padding(.top, 2)

            timeLabels

            Spacer(minLength: 0)

            controlsRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Progress Bar

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.white.opacity(0.12))
                    .frame(height: 2)
                Rectangle()
                    .fill(Color.white.opacity(0.75))
                    .frame(
                        width: progressFraction * geo.size.width,
                        height: 2
                    )
            }
        }
        .frame(height: 2)
    }

    private var timeLabels: some View {
        HStack {
            Text(formatTime(localPosition))
                .font(.system(size: 9, design: .monospaced))
                .foregroundColor(.white.opacity(0.4))
            Spacer()
            Text(formatTime(widget.currentInfo.duration))
                .font(.system(size: 9, design: .monospaced))
                .foregroundColor(.white.opacity(0.4))
        }
    }

    // MARK: - Controls

    private var controlsRow: some View {
        HStack(spacing: 16) {
            mediaButton("backward.fill") { sendMediaKey(18) }
            mediaButton(widget.currentInfo.isPlaying ? "pause.fill" : "play.fill") { sendMediaKey(16) }
            mediaButton("forward.fill") { sendMediaKey(17) }
        }
    }

    private func mediaButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.85))
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers

    private var progressFraction: Double {
        let dur = widget.currentInfo.duration
        guard dur > 0 else { return 0 }
        return min(localPosition / dur, 1.0)
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    private func runningAppIcon(bundleID: String) -> NSImage? {
        NSWorkspace.shared.runningApplications
            .first { $0.bundleIdentifier == bundleID }?
            .icon
    }

    // MARK: - Media Keys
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
}
