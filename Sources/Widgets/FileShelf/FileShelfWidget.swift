import Foundation
import Observation

@Observable
@MainActor
final class FileShelfWidget: Widget {
    let id: WidgetID = .fileShelf
    let preferredOrder: Int = 2
    let supportsExpandedPresentation: Bool = true

    static let maxCapacity = 10

    private(set) var items: [FileShelfItem] = []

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
                if case .fileDropped(let item) = event {
                    self.addItem(item)
                }
            }
        }
    }

    func deactivate() {
        subscriptionTask?.cancel()
        subscriptionTask = nil
    }

    func addItem(_ item: FileShelfItem) {
        items.append(item)
        if items.count > Self.maxCapacity {
            items.removeFirst()
        }
    }

    func removeItem(id: UUID) {
        items.removeAll { $0.id == id }
    }
}
