import XCTest
@testable import NotchPro

@MainActor
final class TimerWidgetTests: XCTestCase {

    func test_initialState_formattedTime_is25Minutes() {
        let widget = TimerWidget()
        XCTAssertEqual(widget.formattedTime, "25:00")
    }

    func test_initialState_isNotRunning() {
        let widget = TimerWidget()
        XCTAssertFalse(widget.isRunning)
    }

    func test_initialState_progress_isZero() {
        let widget = TimerWidget()
        XCTAssertEqual(widget.progress, 0.0, accuracy: 0.001)
    }

    func test_phaseLabel_initialIsFocus() {
        let widget = TimerWidget()
        XCTAssertTrue(widget.phaseLabel.contains("Focus"))
    }

    func test_stop_resetsTime() {
        let widget = TimerWidget()
        widget.start()
        widget.stop()
        XCTAssertFalse(widget.isRunning)
        XCTAssertEqual(widget.formattedTime, "25:00")
    }

    func test_skip_switchesPhaseToRest() {
        let widget = TimerWidget()
        widget.skip()
        XCTAssertTrue(widget.phaseLabel.contains("Rest"))
    }

    func test_skip_twice_switchesBackToFocus() {
        let widget = TimerWidget()
        widget.skip()  // → Rest
        widget.skip()  // → Focus
        XCTAssertTrue(widget.phaseLabel.contains("Focus"))
    }

    func test_widgetID_isTimer() {
        let widget = TimerWidget()
        XCTAssertEqual(widget.id, .timer)
    }
}
