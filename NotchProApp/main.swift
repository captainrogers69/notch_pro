// NotchProApp/main.swift
import AppKit
import Observation

@MainActor
final class NotchProApp: NSObject, NSApplicationDelegate {
    private var windowController: NotchWindowController?
    private var displayObserver: DisplayChangeObserver?
    private var aiEngine: AIActionEngine?
    private var nowPlayingMonitor: NowPlayingMonitor?
    private var hotkeyManager: HotkeyManager?
    private var settingsWindowController: SettingsWindowController?
    private var menuBarController: MenuBarController?
    private let bus = EventBus.shared
    private let appState = AppState()
    private var eventTask: Task<Void, Never>?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let geometryProvider = NotchGeometryProvider()
        let geometry = geometryProvider.currentGeometry()
        appState.update(geometry: geometry)

        // Widgets
        let mediaWidget    = MediaWidget(bus: bus)
        let calendarWidget = CalendarWidget()
        let fileShelfWidget = FileShelfWidget(bus: bus)
        let aiActionWidget = AIActionWidget(bus: bus)
        let timerWidget    = TimerWidget()
        let cameraWidget   = CameraWidget()

        appState.mediaWidget    = mediaWidget
        appState.calendarWidget = calendarWidget
        appState.fileShelfWidget = fileShelfWidget
        appState.aiActionWidget = aiActionWidget
        appState.timerWidget    = timerWidget
        appState.cameraWidget   = cameraWidget

        let registry = WidgetRegistry.shared
        registry.register(mediaWidget)
        registry.register(calendarWidget)
        registry.register(fileShelfWidget)
        registry.register(aiActionWidget)
        registry.register(timerWidget)
        registry.register(cameraWidget)

        // HUD window
        let controller = NotchWindowController(geometry: geometry)
        let hostView = HUDHostView(appState: appState)
        controller.setContentView(hostView)
        controller.show()
        windowController = controller

        // Display change observer
        let observer = DisplayChangeObserver(
            bus: bus,
            geometryProvider: geometryProvider,
            appState: appState
        )
        observer.start()
        displayObserver = observer

        // AI engine
        let engine = AIActionEngine(bus: bus, secureStore: SecureSettingsStore.shared)
        engine.start()
        aiEngine = engine

        // Media monitor
        let monitor = NowPlayingMonitor(bus: bus)
        monitor.start()
        nowPlayingMonitor = monitor

        // Hotkey manager
        let hkManager = HotkeyManager(bus: bus, appState: appState)
        hkManager.start()
        hotkeyManager = hkManager

        // Settings
        let settingsVM = SettingsViewModel(
            secureStore: SecureSettingsStore.shared,
            hotkeyManager: hkManager
        )
        let settingsController = SettingsWindowController(viewModel: settingsVM)
        settingsWindowController = settingsController
        appState.onSettings = { [weak settingsController] in
            settingsController?.showWindow()
        }

        // Menu bar
        let menuBar = MenuBarController(onSettings: { [weak settingsController] in
            settingsController?.showWindow()
        })
        menuBar.setup()
        menuBarController = menuBar

        // Event loop: display reconfiguration
        eventTask = Task { @MainActor in
            for await event in bus.subscribe() {
                if case .displayConfigChanged = event {
                    if case .expanded = appState.hudPresentation {
                        controller.expand(notchGeometry: appState.notchGeometry)
                    } else {
                        controller.update(geometry: appState.notchGeometry)
                    }
                }
            }
        }

        // Resize panel when HUD presentation changes
        observePresentation(controller: controller)
    }

    private func observePresentation(controller: NotchWindowController) {
        withObservationTracking {
            _ = appState.hudPresentation
        } onChange: { [weak self, weak controller] in
            Task { @MainActor [weak self, weak controller] in
                guard let self, let controller else { return }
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
        hotkeyManager?.stop()
        nowPlayingMonitor?.stop()
        aiEngine?.stop()
        displayObserver?.stop()
        let registry = WidgetRegistry.shared
        registry.unregister(.media)
        registry.unregister(.calendar)
        registry.unregister(.fileShelf)
        registry.unregister(.aiAction)
        registry.unregister(.timer)
        registry.unregister(.camera)
        windowController?.hide()
    }
}

let app = NSApplication.shared
let delegate = NotchProApp()
app.delegate = delegate
app.run()
