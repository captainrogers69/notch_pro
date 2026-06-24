import AppKit

final class NotchProApp: NSObject, NSApplicationDelegate {
    private var windowController: NotchWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let controller = NotchWindowController(geometry: NotchGeometry.fallback)
        controller.show()
        windowController = controller
    }

    func applicationWillTerminate(_ notification: Notification) {
        windowController?.hide()
    }
}

let app = NSApplication.shared
let delegate = NotchProApp()
app.delegate = delegate
app.run()
