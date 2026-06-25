import Observation

enum TimerWidgetPhase: Equatable, Sendable {
    case focus
    case rest
}

@Observable
@MainActor
final class TimerWidget: Widget {
    let id: WidgetID = .timer
    let preferredOrder: Int = 4
    let supportsExpandedPresentation: Bool = true

    private(set) var remainingSeconds: Int = 25 * 60
    private(set) var totalSeconds: Int = 25 * 60
    private(set) var isRunning: Bool = false
    private(set) var phase: TimerWidgetPhase = .focus
    private(set) var round: Int = 1

    private var timerTask: Task<Void, Never>?

    func activate() {}

    func deactivate() { stop() }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        timerTask = Task { @MainActor [weak self] in
            while true {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                guard let self, self.isRunning else { return }
                if self.remainingSeconds > 0 {
                    self.remainingSeconds -= 1
                } else {
                    self.isRunning = false
                    return
                }
            }
        }
    }

    func pause() {
        isRunning = false
        timerTask?.cancel()
        timerTask = nil
    }

    func stop() {
        isRunning = false
        timerTask?.cancel()
        timerTask = nil
        remainingSeconds = totalSeconds
    }

    func skip() {
        stop()
        switch phase {
        case .focus:
            phase = .rest
            totalSeconds = 5 * 60
            remainingSeconds = 5 * 60
        case .rest:
            phase = .focus
            totalSeconds = 25 * 60
            remainingSeconds = 25 * 60
            round += 1
        }
    }

    var formattedTime: String {
        let m = remainingSeconds / 60
        let s = remainingSeconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return Double(totalSeconds - remainingSeconds) / Double(totalSeconds)
    }

    var phaseLabel: String {
        switch phase {
        case .focus: return "Focus (\(round)/1)"
        case .rest:  return "Rest (\(round)/1)"
        }
    }
}
