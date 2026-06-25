import SwiftUI

@MainActor
struct MediaWidgetView: View {
    let widget: MediaWidget

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: widget.currentInfo.isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 14))
                .foregroundColor(.white)

            VStack(alignment: .leading, spacing: 2) {
                Text(widget.currentInfo.title.isEmpty ? "Not Playing" : widget.currentInfo.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)

                if !widget.currentInfo.artist.isEmpty {
                    Text(widget.currentInfo.artist)
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.6))
                        .lineLimit(1)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
