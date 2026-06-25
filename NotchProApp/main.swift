import AppKit
import Observation

@MainActor
final class NotchProApp: NSObject, NSApplicationDelegate {
    private var windowController: NotchWindowController?
    private var displayObserver: DisplayChangeObserver?
    private var aiEngine: AIActionEngine?
    private var nowPlayingMonitor: NowPlayingMonitor?
    private let bus = EventBus.shared
    private let appState = AppState()
    private var eventTask: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let geometryProvider = NotchGeometryProvider()
        let geometry = geometryProvider.currentGeometry()
        appState.update(geometry: geometry)

        // Create widget models and wire into AppState for SwiftUI observation
        let mediaWidget = MediaWidget(bus: bus)
        let calendarWidget = CalendarWidget()
        let fileShelfWidget = FileShelfWidget(bus: bus)
        let aiActionWidget = AIActionWidget(bus: bus)

        appState.mediaWidget = mediaWidget
        appState.calendarWidget = calendarWidget
        appState.fileShelfWidget = fileShelfWidget
        appState.aiActionWidget = aiActionWidget

        // Register widgets (calls activate() on each)
        let registry = WidgetRegistry.shared
        registry.register(mediaWidget)
        registry.register(calendarWidget)
        registry.register(fileShelfWidget)
        registry.register(aiActionWidget)

        let controller = NotchWindowController(geometry: geometry)
        let hostView = HUDHostView(appState: appState)
        controller.setContentView(hostView)
        controller.show()
        windowController = controller

        eventTask = Task { @MainActor in
            for await event in bus.subscribe() {
                if case .displayConfigChanged = event {
                    // Preserve expanded state: use expand() if HUD is open, update() if collapsed
                    if case .expanded = appState.hudPresentation {
                        controller.expand(notchGeometry: appState.notchGeometry)
                    } else {
                        controller.update(geometry: appState.notchGeometry)
                    }
                }
            }
        }

        // Observe hudPresentation changes to resize the panel
        observePresentation(controller: controller)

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

        let monitor = NowPlayingMonitor(bus: bus)
        monitor.start()
        nowPlayingMonitor = monitor
    }

    private func observePresentation(controller: NotchWindowController) {
        withObservationTracking {
            _ = appState.hudPresentation
        } onChange: { [weak self, weak controller] in
            Task { @MainActor [weak self, weak controller] in
                guard let self, let controller else { return }
                // Re-register before reading state so rapid transitions are never missed
                self.observePresentation(controller: controller)
                switch self.appState.hudPresentation {
                case .pill:
                    controller.collapse(notchGeometry: self.appState.notchGeometry)
                case .expanded:
                    controller.expand(notchGeometry: self.appState.notchGeometry)
                }
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        eventTask?.cancel()
        nowPlayingMonitor?.stop()
        aiEngine?.stop()
        displayObserver?.stop()
        // Unregister widgets (calls deactivate() on each)
        let registry = WidgetRegistry.shared
        registry.unregister(.media)
        registry.unregister(.calendar)
        registry.unregister(.fileShelf)
        registry.unregister(.aiAction)
        windowController?.hide()
    }
}

let app = NSApplication.shared
let delegate = NotchProApp()
app.delegate = delegate
app.run()
