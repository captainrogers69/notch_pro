import XCTest
@testable import NotchPro

@MainActor
final class WidgetRegistryTests: XCTestCase {

    func test_register_callsActivate() {
        let registry = WidgetRegistry()
        let widget = MockWidget()

        registry.register(widget)

        XCTAssertTrue(widget.activateCalled)
    }

    func test_unregister_callsDeactivate() {
        let registry = WidgetRegistry()
        let widget = MockWidget()
        registry.register(widget)

        registry.unregister(widget.id)

        XCTAssertTrue(widget.deactivateCalled)
    }

    func test_unregister_removesWidgetFromList() {
        let registry = WidgetRegistry()
        let widget = MockWidget()
        registry.register(widget)

        registry.unregister(widget.id)

        XCTAssertTrue(registry.widgets.isEmpty)
    }

    func test_unregister_unknownID_doesNotCrash() {
        let registry = WidgetRegistry()
        // Should complete without crashing
        registry.unregister(.media)
    }

    func test_doubleDeactivate_doesNotCrash() {
        let registry = WidgetRegistry()
        let widget = MockWidget()
        registry.register(widget)

        registry.unregister(widget.id)
        // Calling unregister again on an already-removed widget must be safe
        registry.unregister(widget.id)

        XCTAssertEqual(widget.deactivateCallCount, 1, "deactivate() must be called exactly once")
    }
}

// MARK: - Test double

@MainActor
private final class MockWidget: Widget {
    let id: WidgetID = .media
    let preferredOrder: Int = 0
    let supportsExpandedPresentation: Bool = false

    var activateCalled = false
    var deactivateCalled = false
    var deactivateCallCount = 0

    func activate() { activateCalled = true }
    func deactivate() {
        deactivateCalled = true
        deactivateCallCount += 1
    }
}
