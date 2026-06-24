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

    func test_multipleSubscribers_allReceiveEvent() async {
        let bus = EventBus()
        let stream1 = bus.subscribe()
        let stream2 = bus.subscribe()

        bus.publish(.displayConfigChanged)

        var r1: AppEvent?
        var r2: AppEvent?

        for await e in stream1 { r1 = e; break }
        for await e in stream2 { r2 = e; break }

        XCTAssertEqual(r1, .displayConfigChanged)
        XCTAssertEqual(r2, .displayConfigChanged)
    }
}
