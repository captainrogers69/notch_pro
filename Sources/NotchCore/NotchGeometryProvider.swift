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

    // nonisolated: pure value computation — no NSScreen access.
    nonisolated static func geometry(
        auxiliaryTopLeftArea left: NSRect?,
        auxiliaryTopRightArea right: NSRect?,
        screenFrame: NSRect
    ) -> NotchGeometry {
        let height: CGFloat = 48
        let frame = NSRect(
            x: screenFrame.minX,
            y: screenFrame.maxY - height,
            width: screenFrame.width,
            height: height
        )

        // hasPhysicalNotch: both auxiliary areas exist AND notch gap is positive
        if let left, let right, (right.minX - left.maxX) > 0 {
            return NotchGeometry(frame: frame, hasPhysicalNotch: true)
        }
        return NotchGeometry(frame: frame, hasPhysicalNotch: false)
    }
}
