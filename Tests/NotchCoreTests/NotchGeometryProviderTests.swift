import XCTest
import AppKit
@testable import NotchPro

final class NotchGeometryProviderTests: XCTestCase {

    func test_noAuxiliaryAreas_centeredPill_hasPhysicalNotchFalse() {
        let screenFrame = NSRect(x: 0, y: 0, width: 2560, height: 1440)
        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: nil,
            auxiliaryTopRightArea: nil,
            screenFrame: screenFrame
        )
        XCTAssertFalse(geometry.hasPhysicalNotch)
        // Pill: width=min(380, 2560*0.25)=380, centered at 1280 → x=1090
        XCTAssertEqual(geometry.frame.width, 380)
        XCTAssertEqual(geometry.frame.origin.x, 1090)
        XCTAssertEqual(geometry.frame.height, 48)
        XCTAssertEqual(geometry.frame.maxY, screenFrame.maxY)
        // Expanded: min(max(2560*0.55,700),900)=900, x=1280-450=830
        XCTAssertEqual(geometry.expandedFrame.width, 900)
        XCTAssertEqual(geometry.expandedFrame.origin.x, 830)
        XCTAssertGreaterThanOrEqual(geometry.expandedFrame.width, geometry.frame.width)
    }

    func test_auxiliaryAreas_pillMatchesNotchCutout_hasPhysicalNotchTrue() {
        // left.maxX=162, right.minX=1438 → notch gap = 1276pt
        let left = NSRect(x: 0, y: 1112, width: 162, height: 24)
        let right = NSRect(x: 1438, y: 1112, width: 162, height: 24)
        let screenFrame = NSRect(x: 0, y: 0, width: 1600, height: 1024)
        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: left,
            auxiliaryTopRightArea: right,
            screenFrame: screenFrame
        )
        XCTAssertTrue(geometry.hasPhysicalNotch)
        // Pill = exact notch cutout
        XCTAssertEqual(geometry.frame.origin.x, 162)
        XCTAssertEqual(geometry.frame.width, 1276)
        XCTAssertEqual(geometry.frame.height, 48)
        XCTAssertEqual(geometry.frame.maxY, screenFrame.maxY)
        // Expanded: maxExpanded=max(1600*0.62,700)=992; width=min(max(1276*3.5,700),992)=992
        // notchCenter=800; expandedX=max(0,min(800-496, max(0,1600-992)))=max(0,min(304,608))=304
        XCTAssertEqual(geometry.expandedFrame.width, 992, accuracy: 1)
        XCTAssertEqual(geometry.expandedFrame.origin.x, 304, accuracy: 1)
        // expandedFrame stays within screen bounds
        XCTAssertGreaterThanOrEqual(geometry.expandedFrame.origin.x, screenFrame.minX)
        XCTAssertLessThanOrEqual(geometry.expandedFrame.maxX, screenFrame.maxX)
    }

    func test_zeroWidthNotch_fallsBackToNonNotch_hasPhysicalNotchFalse() {
        // right.minX=400 < left.maxX=500 → negative notch width → no-notch path
        let left = NSRect(x: 0, y: 900, width: 500, height: 24)
        let right = NSRect(x: 400, y: 900, width: 500, height: 24)
        let screenFrame = NSRect(x: 0, y: 0, width: 1600, height: 1024)
        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: left,
            auxiliaryTopRightArea: right,
            screenFrame: screenFrame
        )
        XCTAssertFalse(geometry.hasPhysicalNotch)
        // Pill: min(380, 1600*0.25)=380, centered at 800 → x=610
        XCTAssertEqual(geometry.frame.width, 380)
        XCTAssertEqual(geometry.frame.origin.x, 610)
        XCTAssertEqual(geometry.frame.height, 48)
        XCTAssertFalse(geometry.frame.isNull)
    }

    func test_nonZeroScreenOrigin_pillCenteredOnScreen() {
        // External monitor with non-zero x origin
        let screenFrame = NSRect(x: 2560, y: 0, width: 1920, height: 1080)
        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: nil,
            auxiliaryTopRightArea: nil,
            screenFrame: screenFrame
        )
        // Pill: min(380, 1920*0.25)=380; midX=2560+960=3520; x=3520-190=3330
        XCTAssertEqual(geometry.frame.origin.x, 3330)
        XCTAssertEqual(geometry.frame.width, 380)
        XCTAssertEqual(geometry.frame.height, 48)
        // Expanded is within screen bounds
        XCTAssertGreaterThanOrEqual(geometry.expandedFrame.origin.x, screenFrame.minX)
        XCTAssertLessThanOrEqual(geometry.expandedFrame.maxX, screenFrame.maxX)
    }
}
