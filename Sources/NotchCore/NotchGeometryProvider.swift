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
        let top = screenFrame.maxY - height

        if let left, let right {
            let notchWidth = right.minX - left.maxX
            if notchWidth > 0 {
                // Pill = exact notch cutout
                let pillFrame = NSRect(x: left.maxX, y: top, width: notchWidth, height: height)

                // Expanded = ~3.5× notch width, clamped to [700, 62% screen], centered on notch
                let notchCenterX = (left.maxX + right.minX) / 2
                let maxExpanded = max(screenFrame.width * 0.62, 700)
                let expandedWidth = max(700, min(notchWidth * 3.5, maxExpanded))
                let maxExpandedX = max(screenFrame.minX, screenFrame.maxX - expandedWidth)
                let expandedX = max(screenFrame.minX, min(notchCenterX - expandedWidth / 2, maxExpandedX))
                let expandedFrame = NSRect(x: expandedX, y: top, width: expandedWidth, height: height)

                return NotchGeometry(frame: pillFrame, expandedFrame: expandedFrame, hasPhysicalNotch: true)
            }
        }

        // No physical notch: centered pill + wider expanded, both centered on screen
        let pillWidth = min(380, screenFrame.width * 0.25)
        let pillX = screenFrame.midX - pillWidth / 2
        let pillFrame = NSRect(x: pillX, y: top, width: pillWidth, height: height)

        let expandedWidth = min(max(screenFrame.width * 0.55, 700), 900)
        let expandedX = screenFrame.midX - expandedWidth / 2
        let expandedFrame = NSRect(x: expandedX, y: top, width: expandedWidth, height: height)

        return NotchGeometry(frame: pillFrame, expandedFrame: expandedFrame, hasPhysicalNotch: false)
    }
}
