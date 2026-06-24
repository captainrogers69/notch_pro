import AppKit

struct NotchGeometry: Equatable, Sendable {
    let frame: NSRect
    let hasPhysicalNotch: Bool

    static let fallback = NotchGeometry(
        frame: NSRect(x: 700, y: 0, width: 200, height: 32),
        hasPhysicalNotch: false
    )
}
