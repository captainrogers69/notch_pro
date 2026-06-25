import XCTest
@testable import NotchPro

@MainActor
final class AIActionWidgetTests: XCTestCase {

    func test_initialState_isIdle() {
        let bus = EventBus()
        let widget = AIActionWidget(bus: bus)
        XCTAssertEqual(widget.state, .idle)
    }

    func test_aiActionRequested_setsLoadingState() async {
        let bus = EventBus()
        let widget = AIActionWidget(bus: bus)
        widget.activate()
        await Task.yield()

        bus.publish(.aiActionRequested(actionID: .summarize, clipboardSnapshot: "hello"))

        let deadline = Date().addingTimeInterval(1.0)
        while widget.state != .loading(actionID: .summarize) && Date() < deadline {
            await Task.yield()
        }
        XCTAssertEqual(widget.state, .loading(actionID: .summarize))
    }

    func test_aiResultReady_success_setsResultState() async {
        let bus = EventBus()
        let widget = AIActionWidget(bus: bus)
        widget.activate()
        await Task.yield()

        bus.publish(.aiResultReady(actionID: .explain, result: .success("Explanation text")))

        let deadline = Date().addingTimeInterval(1.0)
        while widget.state != .result(actionID: .explain, text: "Explanation text") && Date() < deadline {
            await Task.yield()
        }
        XCTAssertEqual(widget.state, .result(actionID: .explain, text: "Explanation text"))
    }

    func test_aiResultReady_failure_setsErrorState() async {
        let bus = EventBus()
        let widget = AIActionWidget(bus: bus)
        widget.activate()
        await Task.yield()

        bus.publish(.aiResultReady(actionID: .fixGrammar, result: .failure(.providerAuthFailed)))

        let deadline = Date().addingTimeInterval(1.0)
        let expected = AIActionWidgetState.error(actionID: .fixGrammar, error: .providerAuthFailed)
        while widget.state != expected && Date() < deadline {
            await Task.yield()
        }
        XCTAssertEqual(widget.state, expected)
    }

    func test_widgetID_isAIAction() {
        let bus = EventBus()
        let widget = AIActionWidget(bus: bus)
        XCTAssertEqual(widget.id, .aiAction)
    }

    func test_deactivate_cancelsSubscription_stateBecomesIdle() {
        let bus = EventBus()
        let widget = AIActionWidget(bus: bus)
        widget.activate()
        widget.deactivate()
        XCTAssertEqual(widget.state, .idle)
    }
}
