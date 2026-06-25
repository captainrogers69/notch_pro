import AppKit

struct NotchGeometry: Equatable, Sendable {
    let frame: NSRect
    let hasPhysicalNotch: Bool

    static let fallback = NotchGeometry(
        frame: NSRect(x: 0, y: 0, width: 1440, height: 48),
        hasPhysicalNotch: false
    )
}
