import Foundation

@MainActor
final class EventBus {
    static let shared = EventBus()

    private var continuations: [UUID: AsyncStream<AppEvent>.Continuation] = [:]

    func publish(_ event: AppEvent) {
        for continuation in continuations.values {
            continuation.yield(event)
        }
    }

    func subscribe() -> AsyncStream<AppEvent> {
        let id = UUID()
        let stream = AsyncStream<AppEvent>(bufferingPolicy: .bufferingNewest(10)) { continuation in
            continuations[id] = continuation
            continuation.onTermination = { [weak self] _ in
                Task { @MainActor in
                    self?.continuations.removeValue(forKey: id)
                }
            }
        }
        return stream
    }

    func unsubscribeAll() {
        continuations.values.forEach { $0.finish() }
        continuations.removeAll()
    }
}
