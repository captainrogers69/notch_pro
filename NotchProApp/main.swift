import AppKit

final class NotchProApp: NSObject, NSApplicationDelegate {
    private var windowController: NotchWindowController?
    private var displayObserver: DisplayChangeObserver?
    private var aiEngine: AIActionEngine?
    private let bus = EventBus.shared
    private let appState = AppState()
    private var eventTask: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let geometryProvider = NotchGeometryProvider()
        let geometry = geometryProvider.currentGeometry()

        appState.update(geometry: geometry)

        let controller = NotchWindowController(geometry: geometry)
        let hostView = HUDHostView(appState: appState)
        controller.setContentView(hostView)
        controller.show()
        windowController = controller

        let observer = DisplayChangeObserver(
            bus: bus,
            geometryProvider: geometryProvider,
            appState: appState
        )
        observer.start()
        displayObserver = observer

        let engine = AIActionEngine(bus: bus, secureStore: SecureSettingsStore.shared)
        engine.start()
        aiEngine = engine

        // React to display changes: reposition the window when geometry updates.
        eventTask = Task { @MainActor in
            for await event in bus.subscribe() {
                if case .displayConfigChanged = event {
                    controller.update(geometry: appState.notchGeometry)
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        eventTask?.cancel()
        aiEngine?.stop()
        displayObserver?.stop()
        windowController?.hide()
    }
}

let app = NSApplication.shared
let delegate = NotchProApp()
app.delegate = delegate
app.run()
