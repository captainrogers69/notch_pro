import AppKit
import os

@MainActor
final class NotchGeometryProvider {

    private let logger = Logger(subsystem: "com.notchpro.app", category: "notchGeometry")

    func currentGeometry() -> NotchGeometry {
        guard let screen = NSScreen.main else {
            logger.error("No main screen — using fallback geometry")
            return .fallback
        }
        return Self.geometry(
            auxiliaryTopLeftArea: screen.auxiliaryTopLeftArea,
            auxiliaryTopRightArea: screen.auxiliaryTopRightArea,
            screenFrame: screen.frame
        )
    }

    // Static so tests can call it without a real NSScreen.
    // nonisolated: pure value computation — no NSScreen access.
    nonisolated static func geometry(
        auxiliaryTopLeftArea left: NSRect?,
        auxiliaryTopRightArea right: NSRect?,
        screenFrame: NSRect
    ) -> NotchGeometry {
        guard let left, let right else {
            return NotchGeometry(frame: fallbackFrame(in: screenFrame), hasPhysicalNotch: false)
        }

        let notchWidth = right.minX - left.maxX
        guard notchWidth > 0 else {
            return NotchGeometry(frame: fallbackFrame(in: screenFrame), hasPhysicalNotch: false)
        }

        let height: CGFloat = 32
        let frame = NSRect(
            x: left.maxX,
            y: screenFrame.maxY - height,
            width: notchWidth,
            height: height
        )
        return NotchGeometry(frame: frame, hasPhysicalNotch: true)
    }

    nonisolated private static func fallbackFrame(in screenFrame: NSRect) -> NSRect {
        let width: CGFloat = 200
        let height: CGFloat = 32
        return NSRect(
            x: screenFrame.midX - width / 2,
            y: screenFrame.maxY - height,
            width: width,
            height: height
        )
    }
}
