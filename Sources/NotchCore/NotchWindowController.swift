import AppKit
import SwiftUI
import os

@MainActor
final class NotchWindowController {
    private(set) var panel: NSPanel
    private let logger = Logger(subsystem: "com.notchpro.app", category: "notchWindowController")

    init(geometry: NotchGeometry) {
        let p = NSPanel(
            contentRect: geometry.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        // ORDERING INVARIANT: collectionBehavior and hidesOnDeactivate before isFloatingPanel,
        // isFloatingPanel before level. isFloatingPanel=true resets .level to .floating;
        // setting level last is the fix for the spike-discovered bug.
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        p.hidesOnDeactivate = false
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.isFloatingPanel = true  // must come BEFORE p.level — see test_panelLevel_isScreenSaverAfterConfiguration
        p.level = .screenSaver

        logger.info("NotchWindowController init: frame=\(geometry.frame.debugDescription), level=\(p.level.rawValue)")
        self.panel = p
    }

    func show() {
        panel.orderFrontRegardless()
        logger.info("panel shown: isVisible=\(self.panel.isVisible)")
    }

    func hide() {
        panel.orderOut(nil)
    }

    func update(geometry: NotchGeometry) {
        panel.setFrame(geometry.frame, display: true, animate: false)
        // Re-assert level in case any AppKit internal reset it during setFrame.
        // This guard is cheap (a property compare) and explicit about the invariant.
        if panel.level != .screenSaver {
            logger.error("panel.level was reset during update — re-asserting .screenSaver")
            panel.level = .screenSaver
        }
    }

    func setContentView(_ view: NSView) {
        panel.contentView = view
    }
}
