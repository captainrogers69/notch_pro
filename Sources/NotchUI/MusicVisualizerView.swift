import SwiftUI

@MainActor
struct MusicVisualizerView: View {
    let isPlaying: Bool
    @State private var animating = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            bar(minH: 3, maxH: 14, duration: 0.50)
            bar(minH: 5, maxH: 18, duration: 0.35)
            bar(minH: 3, maxH: 12, duration: 0.60)
            bar(minH: 4, maxH: 16, duration: 0.45)
        }
        .onAppear { animating = isPlaying }
        .onChange(of: isPlaying) { _, v in animating = v }
    }

    private func bar(minH: CGFloat, maxH: CGFloat, duration: Double) -> some View {
        RoundedRectangle(cornerRadius: 1.5)
            .fill(Color.white.opacity(0.45))
            .frame(width: 3, height: animating ? maxH : minH)
            .animation(
                isPlaying
                    ? .easeInOut(duration: duration).repeatForever(autoreverses: true)
                    : .easeInOut(duration: 0.2),
                value: animating
            )
    }
}
