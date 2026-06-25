import AppKit
import SwiftUI

@MainActor
struct MediaWidgetView: View {
    let widget: MediaWidget

    var body: some View {
        HStack(spacing: 12) {
            artworkView
            trackInfoAndControls
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: - Album Art

    @ViewBuilder
    private var artworkView: some View {
        if let data = widget.currentInfo.artworkData,
           let nsImage = NSImage(data: data) {
            Image(nsImage: nsImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.white.opacity(0.07))
                .frame(width: 56, height: 56)
                .overlay(
                    Image(systemName: "music.note")
                        .font(.system(size: 22))
                        .foregroundColor(.white.opacity(0.2))
                )
        }
    }

    // MARK: - Track Info + Controls

    private var trackInfoAndControls: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(widget.currentInfo.title.isEmpty ? "Not Playing" : widget.currentInfo.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(1)

            Text(widget.currentInfo.artist.isEmpty ? " " : widget.currentInfo.artist)
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.5))
                .lineLimit(1)

            Spacer(minLength: 0)

            controlsRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var controlsRow: some View {
        HStack(spacing: 18) {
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

    // MARK: - Media Key Injection

    // Sends a system media key event via CGEventPost.
    // Works on non-sandboxed macOS without Accessibility permission.
    // NX_KEYTYPE_PLAY = 16, NX_KEYTYPE_NEXT = 17, NX_KEYTYPE_PREVIOUS = 18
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
