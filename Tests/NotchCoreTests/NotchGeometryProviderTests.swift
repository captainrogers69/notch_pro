import XCTest
import AppKit
@testable import NotchPro

final class NotchGeometryProviderTests: XCTestCase {

    func test_screenWithNoAuxiliaryAreas_hasPhysicalNotchFalse() {
        // NSScreen can't be easily subclassed in tests; test the geometry computation directly.
        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: nil,
            auxiliaryTopRightArea: nil,
            screenFrame: NSRect(x: 0, y: 0, width: 2560, height: 1440)
        )
        XCTAssertFalse(geometry.hasPhysicalNotch)
    }

    func test_screenWithAuxiliaryAreas_hasPhysicalNotchTrue() {
        // Simulated M-series MacBook notch geometry:
        // left aux area ends at x=162, right aux area starts at x=1438 on a 1600pt-wide display.
        let left = NSRect(x: 0, y: 1112, width: 162, height: 24)
        let right = NSRect(x: 1438, y: 1112, width: 162, height: 24)
        let screenFrame = NSRect(x: 0, y: 0, width: 1600, height: 1024)

        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: left,
            auxiliaryTopRightArea: right,
            screenFrame: screenFrame
        )

        XCTAssertTrue(geometry.hasPhysicalNotch)
        XCTAssertEqual(geometry.frame.origin.x, 162)
        XCTAssertEqual(geometry.frame.width, 1438 - 162)  // 1276
        XCTAssertEqual(geometry.frame.maxY, screenFrame.maxY)
    }

    func test_zeroWidthNotch_gracefullyFallsBackToNoNotch() {
        // Edge case: auxiliary areas exist but right.minX <= left.maxX (degenerate geometry)
        let left = NSRect(x: 0, y: 900, width: 500, height: 24)
        let right = NSRect(x: 400, y: 900, width: 500, height: 24)  // right.minX < left.maxX
        let screenFrame = NSRect(x: 0, y: 0, width: 1600, height: 1024)

        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: left,
            auxiliaryTopRightArea: right,
            screenFrame: screenFrame
        )

        XCTAssertFalse(geometry.hasPhysicalNotch)
        XCTAssertFalse(geometry.frame.isNull)  // must not be NaN/infinite
    }
}
