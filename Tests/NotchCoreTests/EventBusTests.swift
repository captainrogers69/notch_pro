import XCTest
@testable import NotchPro

@MainActor
final class EventBusTests: XCTestCase {

    func test_publish_receivedBySubscriber() async {
        let bus = EventBus()
        let stream = bus.subscribe()

        bus.publish(.displayConfigChanged)

        var received: AppEvent?
        for await event in stream {
            received = event
            break
        }
        XCTAssertEqual(received, .displayConfigChanged)
    }

    func test_multipleSubscribers_allReceiveEvent() async throws {
        let bus = EventBus()
        let stream1 = bus.subscribe()
        let stream2 = bus.subscribe()

        bus.publish(.displayConfigChanged)

        var r1: AppEvent?
        var r2: AppEvent?

        // Drain stream1 with a 5-second timeout so CI never hangs on a dropped event.
        let task1 = Task { @MainActor in
            for await e in stream1 { r1 = e; break }
        }
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask { try await Task.sleep(nanoseconds: 5_000_000_000) }
            group.addTask { await task1.value }
            try await group.next()
            group.cancelAll()
        }
        task1.cancel()

        // Drain stream2 with the same timeout guard.
        let task2 = Task { @MainActor in
            for await e in stream2 { r2 = e; break }
        }
        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask { try await Task.sleep(nanoseconds: 5_000_000_000) }
            group.addTask { await task2.value }
            try await group.next()
            group.cancelAll()
        }
        task2.cancel()

        XCTAssertEqual(r1, .displayConfigChanged)
        XCTAssertEqual(r2, .displayConfigChanged)
    }
}
