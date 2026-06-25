import AppKit
import Carbon.HIToolbox
import os

// Carbon event callback — must be @convention(c); receives HotkeyManager via refcon.
private let carbonHotkeyCallback: EventHandlerProcPtr = { _, event, refcon -> OSStatus in
    guard let event, let refcon else { return OSStatus(eventNotHandledErr) }
    var hotKeyID = EventHotKeyID()
    let err = GetEventParameter(
        event,
        EventParamName(kEventParamDirectObject),
        EventParamType(typeEventHotKeyID),
        nil,
        MemoryLayout<EventHotKeyID>.size,
        nil,
        &hotKeyID
    )
    guard err == noErr else { return OSStatus(eventNotHandledErr) }
    let manager = Unmanaged<HotkeyManager>.fromOpaque(refcon).takeUnretainedValue()
    Task { @MainActor in
        manager.handleHotkeyFired(carbonID: hotKeyID.id)
    }
    return noErr
}

@MainActor
final class HotkeyManager {
    // "NP01" as OSType — uniquely identifies this app's hotkeys in the Carbon event system
    private static let hotkeySig: UInt32 = 0x4E503031

    private let bus: EventBus
    private let appState: AppState
    private let defaults: UserDefaults
    private let logger = Logger(subsystem: "com.notchpro.app", category: "hotkeyManager")

    private var eventHandlerRef: EventHandlerRef?
    private var registeredRefs: [HotkeyID: EventHotKeyRef?] = [:]
    private(set) var registrationFailures: Set<HotkeyID> = []

    init(bus: EventBus, appState: AppState, defaults: UserDefaults = .standard) {
        self.bus = bus
        self.appState = appState
        self.defaults = defaults
    }

    func start() {
        installCarbonEventHandler()
        for id in HotkeyID.allCases {
            register(id)
        }
    }

    func stop() {
        for id in HotkeyID.allCases {
            if let ref = registeredRefs[id], let r = ref {
                UnregisterEventHotKey(r)
            }
        }
        registeredRefs.removeAll()
        registrationFailures = []
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
            eventHandlerRef = nil
        }
    }

    // MARK: - Binding storage

    func binding(for id: HotkeyID) -> HotkeyBinding {
        let key = userDefaultsKey(for: id)
        guard let data = defaults.data(forKey: key),
              let binding = try? JSONDecoder().decode(HotkeyBinding.self, from: data) else {
            return HotkeyBinding.defaultBinding(for: id)
        }
        return binding
    }

    func setBinding(_ binding: HotkeyBinding, for id: HotkeyID) {
        let key = userDefaultsKey(for: id)
        if let data = try? JSONEncoder().encode(binding) {
            defaults.set(data, forKey: key)
        }
        // Re-register this hotkey with the updated binding
        if eventHandlerRef != nil {
            if let old = registeredRefs[id], let r = old {
                UnregisterEventHotKey(r)
            }
            registeredRefs[id] = nil   // clear stale ref before re-register
            register(id)
        }
    }

    // MARK: - Static mappings

    static func carbonID(for id: HotkeyID) -> UInt32 {
        switch id {
        case .aiSummarize:   return 1
        case .aiExplain:     return 2
        case .aiFixGrammar:  return 3
        case .aiTranslate:   return 4
        case .aiExplainError: return 5
        }
    }

    static func aiActionID(for id: HotkeyID) -> AIActionID {
        switch id {
        case .aiSummarize:   return .summarize
        case .aiExplain:     return .explain
        case .aiFixGrammar:  return .fixGrammar
        case .aiTranslate:   return .translate
        case .aiExplainError: return .explainError
        }
    }

    // MARK: - Internal

    func handleHotkeyFired(carbonID id: UInt32) {
        guard let hotkeyID = HotkeyID.allCases.first(where: { Self.carbonID(for: $0) == id }) else {
            return
        }
        // clipboardSnapshot MUST NEVER be logged — see production-readiness.md §4.1
        let clipboardSnapshot = NSPasteboard.general.string(forType: .string) ?? ""
        let actionID = Self.aiActionID(for: hotkeyID)
        appState.hudPresentation = .expanded(.aiAction)
        bus.publish(.aiActionRequested(actionID: actionID, clipboardSnapshot: clipboardSnapshot))
        logger.info("HotkeyManager: hotkey fired, action=\(actionID.rawValue)")
    }

    private func installCarbonEventHandler() {
        guard eventHandlerRef == nil else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let status = InstallEventHandler(
            GetApplicationEventTarget(),
            carbonHotkeyCallback,
            1,
            &eventType,
            selfPtr,
            &eventHandlerRef
        )
        if status != noErr {
            logger.error("HotkeyManager: InstallEventHandler failed, status=\(status)")
        }
    }

    private func register(_ id: HotkeyID) {
        let b = binding(for: id)
        var ref: EventHotKeyRef?
        var hkID = EventHotKeyID(signature: Self.hotkeySig, id: Self.carbonID(for: id))
        let status = RegisterEventHotKey(
            b.keyCode,
            b.modifiers,
            hkID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if status == noErr {
            registeredRefs[id] = ref
            registrationFailures.remove(id)
        } else {
            registrationFailures.insert(id)
            logger.warning("HotkeyManager: failed to register hotkey \(id.rawValue), status=\(status)")
        }
    }

    private func userDefaultsKey(for id: HotkeyID) -> String {
        "com.notchpro.hotkey.\(id.rawValue)"
    }
}
