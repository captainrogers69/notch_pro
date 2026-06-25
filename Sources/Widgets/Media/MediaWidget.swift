import Observation

@Observable
@MainActor
final class MediaWidget: Widget {
    let id: WidgetID = .media
    let preferredOrder: Int = 0
    let supportsExpandedPresentation: Bool = true

    private(set) var currentInfo: NowPlayingInfo = .empty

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
                if case .nowPlayingChanged(let info) = event {
                    self.currentInfo = info
                }
            }
        }
    }

    func deactivate() {
        subscriptionTask?.cancel()
        subscriptionTask = nil
        currentInfo = .empty
    }
}
