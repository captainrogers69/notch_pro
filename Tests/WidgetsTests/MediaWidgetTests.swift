import XCTest
@testable import NotchPro

@MainActor
final class MediaWidgetTests: XCTestCase {

    func test_initialState_isEmptyNowPlaying() {
        let bus = EventBus()
        let widget = MediaWidget(bus: bus)
        XCTAssertEqual(widget.currentInfo, .empty)
    }

    func test_nowPlayingChanged_updatesCurrentInfo() async {
        let bus = EventBus()
        let widget = MediaWidget(bus: bus)
        widget.activate()

        let expected = NowPlayingInfo(title: "Test Song", artist: "Test Artist", isPlaying: true)
        let expectation = XCTestExpectation(description: "currentInfo updated")

        Task { @MainActor in
            // wait for widget to reach suspension point
            await Task.yield()
            bus.publish(.nowPlayingChanged(expected))
        }

        // poll until updated or timeout
        let deadline = Date().addingTimeInterval(1.0)
        while widget.currentInfo != expected && Date() < deadline {
            await Task.yield()
        }
        XCTAssertEqual(widget.currentInfo, expected)
        expectation.fulfill()
        await fulfillment(of: [expectation], timeout: 1.5)
    }

    func test_deactivate_stopsReceivingEvents() async {
        let bus = EventBus()
        let widget = MediaWidget(bus: bus)
        widget.activate()
        await Task.yield()
        widget.deactivate()
        await Task.yield()

        let info = NowPlayingInfo(title: "After Stop", artist: "X", isPlaying: false)
        bus.publish(.nowPlayingChanged(info))
        await Task.yield()

        XCTAssertEqual(widget.currentInfo, .empty)
    }

    func test_widgetID_isMedia() {
        let bus = EventBus()
        let widget = MediaWidget(bus: bus)
        XCTAssertEqual(widget.id, .media)
    }

    func test_supportsExpandedPresentation_isTrue() {
        let bus = EventBus()
        let widget = MediaWidget(bus: bus)
        XCTAssertTrue(widget.supportsExpandedPresentation)
    }

    func test_nowPlayingInfo_withArtwork_equalsSameData() {
        let data = Data([0x89, 0x50, 0x4E, 0x47])
        let a = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, artworkData: data)
        let b = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, artworkData: data)
        XCTAssertEqual(a, b)
    }

    func test_nowPlayingInfo_differentArtwork_notEqual() {
        let a = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, artworkData: Data([0x01]))
        let b = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, artworkData: Data([0x02]))
        XCTAssertNotEqual(a, b)
    }

    func test_nowPlayingInfo_playbackPositionAndDuration_defaultToZero() {
        let info = NowPlayingInfo(title: "T", artist: "A", isPlaying: true)
        XCTAssertEqual(info.playbackPosition, 0)
        XCTAssertEqual(info.duration, 0)
        XCTAssertNil(info.sourceApp)
    }

    func test_nowPlayingInfo_withPlaybackData_equality() {
        let a = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, playbackPosition: 30, duration: 180, sourceApp: "com.spotify.client")
        let b = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, playbackPosition: 30, duration: 180, sourceApp: "com.spotify.client")
        XCTAssertEqual(a, b)
    }

    func test_nowPlayingInfo_differentPlaybackPosition_notEqual() {
        let a = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, playbackPosition: 30, duration: 180)
        let b = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, playbackPosition: 60, duration: 180)
        XCTAssertNotEqual(a, b)
    }
}
