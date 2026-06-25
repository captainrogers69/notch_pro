import XCTest
import AppKit
@testable import NotchPro

final class NotchGeometryProviderTests: XCTestCase {

    func test_noAuxiliaryAreas_fullScreenWidth_hasPhysicalNotchFalse() {
        let screenFrame = NSRect(x: 0, y: 0, width: 2560, height: 1440)
        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: nil,
            auxiliaryTopRightArea: nil,
            screenFrame: screenFrame
        )
        XCTAssertFalse(geometry.hasPhysicalNotch)
        XCTAssertEqual(geometry.frame.origin.x, 0)
        XCTAssertEqual(geometry.frame.width, 2560)
        XCTAssertEqual(geometry.frame.height, 48)
        XCTAssertEqual(geometry.frame.maxY, screenFrame.maxY)
    }

    func test_auxiliaryAreas_fullScreenWidth_hasPhysicalNotchTrue() {
        let left = NSRect(x: 0, y: 1112, width: 162, height: 24)
        let right = NSRect(x: 1438, y: 1112, width: 162, height: 24)
        let screenFrame = NSRect(x: 0, y: 0, width: 1600, height: 1024)
        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: left,
            auxiliaryTopRightArea: right,
            screenFrame: screenFrame
        )
        XCTAssertTrue(geometry.hasPhysicalNotch)
        // Frame is full screen width, NOT notch width
        XCTAssertEqual(geometry.frame.origin.x, 0)
        XCTAssertEqual(geometry.frame.width, 1600)
        XCTAssertEqual(geometry.frame.height, 48)
        XCTAssertEqual(geometry.frame.maxY, screenFrame.maxY)
    }

    func test_zeroWidthNotch_fullScreenWidthFallback_hasPhysicalNotchFalse() {
        let left = NSRect(x: 0, y: 900, width: 500, height: 24)
        let right = NSRect(x: 400, y: 900, width: 500, height: 24)
        let screenFrame = NSRect(x: 0, y: 0, width: 1600, height: 1024)
        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: left,
            auxiliaryTopRightArea: right,
            screenFrame: screenFrame
        )
        XCTAssertFalse(geometry.hasPhysicalNotch)
        XCTAssertEqual(geometry.frame.width, 1600)
        XCTAssertEqual(geometry.frame.height, 48)
        XCTAssertFalse(geometry.frame.isNull)
    }

    func test_nonZeroScreenOrigin_frameStartsAtScreenLeft() {
        // External monitor may have non-zero x origin
        let screenFrame = NSRect(x: 2560, y: 0, width: 1920, height: 1080)
        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: nil,
            auxiliaryTopRightArea: nil,
            screenFrame: screenFrame
        )
        XCTAssertEqual(geometry.frame.origin.x, 2560)
        XCTAssertEqual(geometry.frame.width, 1920)
        XCTAssertEqual(geometry.frame.height, 48)
    }
}
