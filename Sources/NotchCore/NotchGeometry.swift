import AppKit

struct NotchGeometry: Equatable, Sendable {
    let frame: NSRect          // pill frame — matches notch cutout width
    let expandedFrame: NSRect  // wider frame for expanded HUD state
    let hasPhysicalNotch: Bool

    init(frame: NSRect, expandedFrame: NSRect? = nil, hasPhysicalNotch: Bool) {
        self.frame = frame
        self.expandedFrame = expandedFrame ?? frame
        self.hasPhysicalNotch = hasPhysicalNotch
    }

    // Centered on a 1440-pt-wide screen; used when NSScreen.main is unavailable.
    static let fallback = NotchGeometry(
        frame: NSRect(x: 530, y: 0, width: 380, height: 48),
        expandedFrame: NSRect(x: 270, y: 0, width: 900, height: 48),
        hasPhysicalNotch: false
    )
}
