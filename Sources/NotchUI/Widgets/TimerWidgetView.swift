import SwiftUI

@MainActor
struct TimerWidgetView: View {
    let widget: TimerWidget

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Phase label
            HStack(spacing: 4) {
                Text("🌱")
                    .font(.system(size: 10))
                Text(widget.phaseLabel)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.65))
                Spacer()
            }
            .padding(.bottom, 4)

            // Time display
            Text(widget.formattedTime)
                .font(.system(size: 26, weight: .bold, design: .monospaced))
                .foregroundColor(.white)

            // Progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 2)
                    Rectangle()
                        .fill(Color.green)
                        .frame(width: geo.size.width * widget.progress, height: 2)
                }
            }
            .frame(height: 2)
            .padding(.vertical, 8)

            Spacer(minLength: 0)

            // Controls
            HStack(spacing: 16) {
                timerButton("arrow.counterclockwise") { widget.stop() }
                timerButton(widget.isRunning ? "pause.fill" : "play.fill") {
                    if widget.isRunning { widget.pause() } else { widget.start() }
                }
                timerButton("forward.end.fill") { widget.skip() }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func timerButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.7))
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
