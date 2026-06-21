import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var panel: NSPanel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let screen = NSScreen.main else {
            print("SPIKE: no NSScreen.main, aborting")
            return
        }

        let notchFrame = Self.computeNotchFrame(on: screen)

        let panel = NSPanel(
            contentRect: notchFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        // isFloatingPanel=true silently resets .level back to .floating — must set level LAST.
        panel.level = .screenSaver
        panel.contentView = NSHostingView(rootView: SpikeView())

        panel.orderFrontRegardless()
        self.panel = panel

        print("SPIKE: screen.frame = \(screen.frame)")
        print("SPIKE: screen.safeAreaInsets = \(screen.safeAreaInsets)")
        print("SPIKE: screen.auxiliaryTopLeftArea = \(String(describing: screen.auxiliaryTopLeftArea))")
        print("SPIKE: screen.auxiliaryTopRightArea = \(String(describing: screen.auxiliaryTopRightArea))")
        print("SPIKE: computed notch frame = \(notchFrame)")
        print("SPIKE: panel.isVisible = \(panel.isVisible), panel.level = \(panel.level.rawValue)")
    }

    private static func computeNotchFrame(on screen: NSScreen) -> NSRect {
        // auxiliaryTopLeftArea/auxiliaryTopRightArea are optional NSRect? — nil on
        // displays with no notch (confirmed empirically here, not just "likely" per prior research).
        if let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            let notchWidth = right.minX - left.maxX
            if notchWidth > 0 {
                let height: CGFloat = 32
                return NSRect(x: left.maxX, y: screen.frame.maxY - height, width: notchWidth, height: height)
            }
        }

        // No physical notch (external display / older Mac) — center a test bar so the spike is still visible.
        let width: CGFloat = 200
        let height: CGFloat = 32
        return NSRect(x: screen.frame.midX - width / 2, y: screen.frame.maxY - height, width: width, height: height)
    }
}

private struct SpikeView: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 10)
            .fill(Color.black)
            .overlay(
                Text("SPIKE")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(.white)
            )
    }
}
