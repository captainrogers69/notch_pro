import XCTest
@testable import NotchPro

@MainActor
final class NowPlayingMonitorTests: XCTestCase {

    func test_appleMusicNotification_parsesNameAndArtistKeys() async {
        let bus = EventBus()
        let monitor = NowPlayingMonitor(bus: bus)
        monitor.start()

        let expectation = XCTestExpectation(description: "nowPlayingChanged received")
        var received: NowPlayingInfo?
        let task = Task { @MainActor in
            for await event in bus.subscribe() {
                if case .nowPlayingChanged(let info) = event {
                    received = info
                    expectation.fulfill()
                    break
                }
            }
        }
        await Task.yield()

        DistributedNotificationCenter.default().post(
            name: NSNotification.Name("com.apple.Music.playerInfo"),
            object: nil,
            userInfo: [
                "Name": "Test Song",
                "Artist": "Test Artist",
                "Player State": "Playing"
            ]
        )

        await fulfillment(of: [expectation], timeout: 2.0)
        task.cancel()
        monitor.stop()

        XCTAssertEqual(received?.title, "Test Song")
        XCTAssertEqual(received?.artist, "Test Artist")
        XCTAssertEqual(received?.isPlaying, true)
        XCTAssertNil(received?.artworkData)
    }

    func test_spotifyNotification_parsesNameAndArtistKeys() async {
        let bus = EventBus()
        let monitor = NowPlayingMonitor(bus: bus)
        monitor.start()

        let expectation = XCTestExpectation(description: "nowPlayingChanged received")
        var received: NowPlayingInfo?
        let task = Task { @MainActor in
            for await event in bus.subscribe() {
                if case .nowPlayingChanged(let info) = event {
                    received = info
                    expectation.fulfill()
                    break
                }
            }
        }
        await Task.yield()

        DistributedNotificationCenter.default().post(
            name: NSNotification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil,
            userInfo: [
                "Name": "Spotify Song",
                "Artist": "Spotify Artist",
                "Player State": "Paused"
            ]
        )

        await fulfillment(of: [expectation], timeout: 2.0)
        task.cancel()
        monitor.stop()

        XCTAssertEqual(received?.title, "Spotify Song")
        XCTAssertEqual(received?.artist, "Spotify Artist")
        XCTAssertEqual(received?.isPlaying, false)
        XCTAssertNil(received?.artworkData)
    }

    func test_start_isIdempotent_secondCallDoesNotDoubleRegister() {
        let bus = EventBus()
        let monitor = NowPlayingMonitor(bus: bus)
        monitor.start()
        monitor.start()  // should be a no-op
        monitor.stop()
    }

    func test_stop_preventsEventsAfterStop() async {
        let bus = EventBus()
        let monitor = NowPlayingMonitor(bus: bus)
        monitor.start()
        await Task.yield()
        monitor.stop()
        await Task.yield()

        var received = false
        let task = Task { @MainActor in
            for await event in bus.subscribe() {
                if case .nowPlayingChanged = event {
                    received = true
                    break
                }
            }
        }
        await Task.yield()

        DistributedNotificationCenter.default().post(
            name: NSNotification.Name("com.apple.Music.playerInfo"),
            object: nil,
            userInfo: ["Name": "X", "Artist": "Y", "Player State": "Playing"]
        )

        try? await Task.sleep(nanoseconds: 200_000_000) // 200ms
        task.cancel()
        XCTAssertFalse(received)
    }
}
