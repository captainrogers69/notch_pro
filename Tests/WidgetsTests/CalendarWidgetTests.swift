import XCTest
@testable import NotchPro

@MainActor
final class CalendarWidgetTests: XCTestCase {

    func test_initialState_isEmpty() {
        let widget = CalendarWidget(provider: MockCalendarProvider(granted: true, events: []))
        XCTAssertTrue(widget.upcomingEvents.isEmpty)
        XCTAssertEqual(widget.accessState, .notDetermined)
    }

    func test_activate_requestsAccess() async {
        let mock = MockCalendarProvider(granted: true, events: [])
        let widget = CalendarWidget(provider: mock)
        widget.activate()
        // give async load time to run
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertTrue(mock.accessRequested)
    }

    func test_accessGranted_loadsEvents() async {
        let events = [
            CalendarEvent(title: "Team Standup", startDate: Date().addingTimeInterval(3600))
        ]
        let mock = MockCalendarProvider(granted: true, events: events)
        let widget = CalendarWidget(provider: mock)
        widget.activate()
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(widget.upcomingEvents, events)
        XCTAssertEqual(widget.accessState, .granted)
    }

    func test_accessDenied_setsErrorState() async {
        let mock = MockCalendarProvider(granted: false, events: [])
        let widget = CalendarWidget(provider: mock)
        widget.activate()
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(widget.accessState, .denied)
        XCTAssertTrue(widget.upcomingEvents.isEmpty)
    }

    func test_widgetID_isCalendar() {
        let widget = CalendarWidget(provider: MockCalendarProvider(granted: true, events: []))
        XCTAssertEqual(widget.id, .calendar)
    }

    func test_deactivate_doesNotCrash() {
        let widget = CalendarWidget(provider: MockCalendarProvider(granted: true, events: []))
        widget.activate()
        widget.deactivate()
    }
}

// MARK: - Mock

@MainActor
final class MockCalendarProvider: CalendarProviding {
    let grantedResult: Bool
    let eventsResult: [CalendarEvent]
    private(set) var accessRequested = false

    init(granted: Bool, events: [CalendarEvent]) {
        self.grantedResult = granted
        self.eventsResult = events
    }

    func requestAccess() async -> Bool {
        accessRequested = true
        return grantedResult
    }

    func upcomingEvents(limit: Int) async -> [CalendarEvent] {
        eventsResult
    }
}
