import XCTest
import AppKit
@testable import NotchPro

@MainActor
final class NotchWindowControllerTests: XCTestCase {

    /// CANONICAL REGRESSION GUARD: isFloatingPanel=true silently resets .level back to .floating.
    /// The fix (set level AFTER isFloatingPanel) must never be undone.
    /// Found empirically in Spikes/WindowLevelSpike/AppDelegate.swift:25-28.
    func test_panelLevel_isScreenSaverAfterConfiguration() {
        let controller = NotchWindowController(
            geometry: NotchGeometry(
                frame: NSRect(x: 700, y: 900, width: 200, height: 32),
                hasPhysicalNotch: true
            )
        )
        XCTAssertEqual(
            controller.panel.level,
            .screenSaver,
            "panel.level must be .screenSaver after full configuration. " +
            "If this fails, isFloatingPanel=true was set AFTER level, resetting it."
        )
    }

    func test_panelCollectionBehavior_containsRequiredFlags() {
        let controller = NotchWindowController(
            geometry: NotchGeometry(
                frame: NSRect(x: 700, y: 900, width: 200, height: 32),
                hasPhysicalNotch: true
            )
        )
        let behavior = controller.panel.collectionBehavior
        XCTAssertTrue(behavior.contains(.canJoinAllSpaces))
        XCTAssertTrue(behavior.contains(.fullScreenAuxiliary))
        XCTAssertTrue(behavior.contains(.stationary))
        XCTAssertTrue(behavior.contains(.ignoresCycle))
    }

    func test_panelIsTransparent() {
        let controller = NotchWindowController(
            geometry: NotchGeometry(
                frame: NSRect(x: 700, y: 900, width: 200, height: 32),
                hasPhysicalNotch: true
            )
        )
        XCTAssertTrue(controller.panel.isOpaque == false)
        XCTAssertEqual(controller.panel.backgroundColor, .clear)
        XCTAssertFalse(controller.panel.hasShadow)
    }

    func test_panelDoesNotHideOnDeactivate() {
        let controller = NotchWindowController(
            geometry: NotchGeometry(
                frame: NSRect(x: 700, y: 900, width: 200, height: 32),
                hasPhysicalNotch: true
            )
        )
        XCTAssertFalse(controller.panel.hidesOnDeactivate)
    }

    func test_updateGeometry_repositionsPanel() {
        let controller = NotchWindowController(
            geometry: NotchGeometry(
                frame: NSRect(x: 700, y: 900, width: 200, height: 32),
                hasPhysicalNotch: true
            )
        )
        let newGeometry = NotchGeometry(
            frame: NSRect(x: 100, y: 800, width: 300, height: 32),
            hasPhysicalNotch: true
        )
        controller.update(geometry: newGeometry)
        XCTAssertEqual(controller.panel.frame, newGeometry.frame)
        // Level must survive a frame update — guard against any code path that re-sets isFloatingPanel.
        XCTAssertEqual(controller.panel.level, .screenSaver)
    }

    func test_updateGeometry_recoversLevelAfterDrift() {
        let controller = NotchWindowController(
            geometry: NotchGeometry(frame: NSRect(x: 700, y: 900, width: 200, height: 32), hasPhysicalNotch: true)
        )
        // Simulate AppKit drifting the level (e.g. after setFrame on some macOS versions)
        controller.panel.level = .floating  // force drift
        XCTAssertNotEqual(controller.panel.level, .screenSaver, "Pre-condition: level was drifted")

        controller.update(geometry: NotchGeometry(frame: NSRect(x: 100, y: 800, width: 300, height: 32), hasPhysicalNotch: true))

        XCTAssertEqual(controller.panel.level, .screenSaver, "update(geometry:) must recover level after drift")
    }
}
