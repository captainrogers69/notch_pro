import Observation

enum AIActionWidgetState: Equatable, Sendable {
    case idle
    case loading(actionID: AIActionID)
    case result(actionID: AIActionID, text: String) // text must never be logged
    case error(actionID: AIActionID, error: AIActionError)
}

@Observable
@MainActor
final class AIActionWidget: Widget {
    let id: WidgetID = .aiAction
    let preferredOrder: Int = 3
    let supportsExpandedPresentation: Bool = true

    private(set) var state: AIActionWidgetState = .idle

    private let bus: EventBus
    private var subscriptionTask: Task<Void, Never>?

    init(bus: EventBus) {
        self.bus = bus
    }

    func activate() {
        guard subscriptionTask == nil else { return }
        subscriptionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for await event in self.bus.subscribe() {
                guard !Task.isCancelled else { return }
                switch event {
                case .aiActionRequested(let actionID, _):
                    self.state = .loading(actionID: actionID)
                case .aiResultReady(let actionID, let result):
                    switch result {
                    case .success(let text):
                        // text displayed in UI only, never logged
                        self.state = .result(actionID: actionID, text: text)
                    case .failure(let error):
                        self.state = .error(actionID: actionID, error: error)
                    }
                default:
                    break
                }
            }
        }
    }

    func deactivate() {
        subscriptionTask?.cancel()
        subscriptionTask = nil
        state = .idle
    }

    func resetToIdle() {
        state = .idle
    }
}
