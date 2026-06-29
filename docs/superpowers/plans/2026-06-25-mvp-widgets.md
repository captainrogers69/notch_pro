# MVP Widgets Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Implement the four MVP widgets (Media, Calendar, FileShelf, AIAction) as observable `@MainActor` classes with SwiftUI views, wire them into the HUD, and add `@MainActor` enforcement to the Widget protocol and WidgetRegistry.

**Architecture:** Each widget is an `@Observable @MainActor final class` that implements the `Widget` protocol — it is both the lifecycle manager (activate/deactivate) and the observable model for its SwiftUI view. Widget views live in `Sources/NotchUI/Widgets/`. `WidgetContentView` routes the expanded HUD presentation to the correct widget view. `NowPlayingMonitor` (DistributedNotificationCenter) publishes media events to EventBus independently of MediaWidget.

**Tech Stack:** Swift 5.9, SwiftUI, AppKit, `@Observable` (Observation framework), EventBus (AsyncStream), EventKit (CalendarWidget), NSDistributedNotificationCenter (NowPlayingMonitor), XCTest with `XCTestExpectation` for async widget tests.

## Global Constraints

- macOS 14.0+ deployment target; Swift 5.9; `SWIFT_STRICT_CONCURRENCY = complete`
- All widget classes: `@Observable @MainActor final class`
- Widget protocol and WidgetRegistry: `@MainActor`
- `clipboardSnapshot` and AI response text: NEVER logged at any level
- No `com.apple.security.app-sandbox` entitlement
- EventBus is `@MainActor`; `bus.publish()` is synchronous (non-async)
- WidgetID cases for MVP widgets: `.media`, `.calendar`, `.fileShelf`, `.aiAction`
- `.notifications` and `.liveActivity` are V2 stubs — do not implement
- FileShelf max capacity: 10 items (drop oldest when full)
- `AIActionWidgetState.result` text is displayable in UI but must never be logged
- All test classes touching `@MainActor` types must be annotated `@MainActor`

---

## File Map

**New files:**
- `Sources/Widgets/Media/NowPlayingMonitor.swift` — polls DistributedNotificationCenter, publishes `.nowPlayingChanged`
- `Sources/Widgets/Media/MediaWidget.swift` — Widget impl + observable model
- `Sources/Widgets/Calendar/CalendarProviding.swift` — protocol + CalendarEvent type
- `Sources/Widgets/Calendar/SystemCalendarProvider.swift` — EventKit impl
- `Sources/Widgets/Calendar/CalendarWidget.swift` — Widget impl + observable model
- `Sources/Widgets/FileShelf/FileShelfWidget.swift` — Widget impl + observable model
- `Sources/Widgets/AIAction/AIActionWidget.swift` — Widget impl + observable model
- `Sources/NotchUI/WidgetContentView.swift` — routes expanded HUD to widget views
- `Sources/NotchUI/Widgets/MediaWidgetView.swift` — SwiftUI view
- `Sources/NotchUI/Widgets/CalendarWidgetView.swift` — SwiftUI view
- `Sources/NotchUI/Widgets/FileShelfWidgetView.swift` — SwiftUI view
- `Sources/NotchUI/Widgets/AIActionWidgetView.swift` — SwiftUI view
- `Tests/WidgetsTests/MediaWidgetTests.swift`
- `Tests/WidgetsTests/CalendarWidgetTests.swift`
- `Tests/WidgetsTests/FileShelfWidgetTests.swift`
- `Tests/WidgetsTests/AIActionWidgetTests.swift`

**Modified files:**
- `Sources/WidgetKit/Widget.swift` — add `@MainActor`
- `Sources/WidgetKit/WidgetRegistry.swift` — add `@MainActor`
- `Sources/NotchCore/AppState.swift` — add typed widget refs (set by main.swift)
- `Sources/NotchUI/HUDHostView.swift` — accept widget models
- `Sources/NotchUI/NotchPillView.swift` — show WidgetContentView when expanded
- `NotchProApp/main.swift` — create + register widgets, wire NowPlayingMonitor
- `NotchProApp/Info.plist` — add `NSCalendarsUsageDescription`
- `Tests/WidgetKitTests/WidgetRegistryTests.swift` — add `@MainActor`

---

## Task 1: @MainActor on Widget + WidgetRegistry + WidgetContentView scaffold

**Files:**
- Modify: `Sources/WidgetKit/Widget.swift`
- Modify: `Sources/WidgetKit/WidgetRegistry.swift`
- Modify: `Sources/NotchUI/NotchPillView.swift`
- Create: `Sources/NotchUI/WidgetContentView.swift`
- Modify: `Tests/WidgetKitTests/WidgetRegistryTests.swift`

**Interfaces:**
- Produces: `WidgetContentView` (stub — text placeholders only; replaced in Task 7)

- [ ] **Step 1: Update Widget protocol**

```swift
// Sources/WidgetKit/Widget.swift
@MainActor
protocol Widget: AnyObject, Identifiable<WidgetID> {
    var id: WidgetID { get }
    var preferredOrder: Int { get }
    var supportsExpandedPresentation: Bool { get }
    func activate()
    func deactivate()
}
```

- [ ] **Step 2: Update WidgetRegistry**

```swift
// Sources/WidgetKit/WidgetRegistry.swift
import os

@MainActor
final class WidgetRegistry {
    static let shared = WidgetRegistry()
    private(set) var widgets: [any Widget] = []
    private let logger = Logger(subsystem: "com.notchpro.app", category: "widgetRegistry")

    func register(_ widget: any Widget) {
        widgets.append(widget)
        widget.activate()
        logger.info("Widget registered: \(widget.id.rawValue)")
    }

    func unregister(_ id: WidgetID) {
        guard let index = widgets.firstIndex(where: { $0.id == id }) else {
            logger.info("unregister called for unknown widget id: \(id.rawValue) — no-op")
            return
        }
        let widget = widgets[index]
        widgets.remove(at: index)
        widget.deactivate()
        logger.info("Widget unregistered: \(id.rawValue)")
    }
}
```

- [ ] **Step 3: Create WidgetContentView stub**

```swift
// Sources/NotchUI/WidgetContentView.swift
import SwiftUI

@MainActor
struct WidgetContentView: View {
    let appState: AppState

    var body: some View {
        if case .expanded(let widgetID) = appState.hudPresentation {
            expandedContent(for: widgetID)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func expandedContent(for id: WidgetID) -> some View {
        switch id {
        case .media:
            Text("♫").font(.system(size: 11)).foregroundColor(.white.opacity(0.7))
        case .calendar:
            Text("📅").font(.system(size: 11)).foregroundColor(.white.opacity(0.7))
        case .fileShelf:
            Text("📁").font(.system(size: 11)).foregroundColor(.white.opacity(0.7))
        case .aiAction:
            Text("✦").font(.system(size: 11)).foregroundColor(.white.opacity(0.7))
        case .notifications, .liveActivity:
            EmptyView()
        }
    }
}
```

- [ ] **Step 4: Update NotchPillView to show WidgetContentView in expanded state**

Replace the existing `NotchPillView.swift` body — the ZStack content changes for expanded:

```swift
// Sources/NotchUI/NotchPillView.swift
import SwiftUI

struct NotchPillView: View {
    @State private var isHovered = false
    let appState: AppState

    private var pillWidth: CGFloat {
        switch appState.hudPresentation {
        case .pill:
            return isHovered ? 160 : 126
        case .expanded:
            return appState.notchGeometry.frame.width
        }
    }

    private var pillHeight: CGFloat {
        switch appState.hudPresentation {
        case .pill: return isHovered ? 36 : 32
        case .expanded: return 200
        }
    }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: appState.notchGeometry.hasPhysicalNotch ? 0 : 12)
                .fill(Color.black)
                .frame(width: pillWidth, height: pillHeight)
                .animation(.spring(response: 0.25, dampingFraction: 0.8), value: appState.hudPresentation)
                .animation(.easeInOut(duration: 0.15), value: isHovered)

            switch appState.hudPresentation {
            case .pill:
                Text("◆")
                    .font(.system(size: 9))
                    .foregroundColor(.white.opacity(0.4))
            case .expanded:
                WidgetContentView(appState: appState)
                    .frame(width: pillWidth, height: pillHeight)
            }
        }
        .onHover { hovering in
            isHovered = hovering
        }
        .onTapGesture {
            if case .pill = appState.hudPresentation {
                appState.hudPresentation = .expanded(.media)
            } else {
                appState.hudPresentation = .pill
            }
        }
    }
}
```

- [ ] **Step 5: Update WidgetRegistryTests — add @MainActor**

```swift
// Tests/WidgetKitTests/WidgetRegistryTests.swift
import XCTest
@testable import NotchPro

@MainActor
final class WidgetRegistryTests: XCTestCase {

    func test_register_callsActivate() {
        let registry = WidgetRegistry()
        let widget = MockWidget()
        registry.register(widget)
        XCTAssertTrue(widget.activateCalled)
    }

    func test_unregister_callsDeactivate() {
        let registry = WidgetRegistry()
        let widget = MockWidget()
        registry.register(widget)
        registry.unregister(widget.id)
        XCTAssertTrue(widget.deactivateCalled)
    }

    func test_unregister_removesWidgetFromList() {
        let registry = WidgetRegistry()
        let widget = MockWidget()
        registry.register(widget)
        registry.unregister(widget.id)
        XCTAssertTrue(registry.widgets.isEmpty)
    }

    func test_unregister_unknownID_doesNotCrash() {
        let registry = WidgetRegistry()
        registry.unregister(.media)
    }

    func test_doubleDeactivate_doesNotCrash() {
        let registry = WidgetRegistry()
        let widget = MockWidget()
        registry.register(widget)
        registry.unregister(widget.id)
        registry.unregister(widget.id)
        XCTAssertEqual(widget.deactivateCallCount, 1)
    }
}

@MainActor
private final class MockWidget: Widget {
    let id: WidgetID = .media
    let preferredOrder: Int = 0
    let supportsExpandedPresentation: Bool = false
    var activateCalled = false
    var deactivateCalled = false
    var deactivateCallCount = 0
    func activate() { activateCalled = true }
    func deactivate() {
        deactivateCalled = true
        deactivateCallCount += 1
    }
}
```

- [ ] **Step 6: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/WidgetRegistryTests 2>&1 | grep -E "(Test Suite|passed|FAIL|error:)"
```

Expected: `Test Suite 'WidgetRegistryTests' passed`

- [ ] **Step 7: Commit**

```bash
git add Sources/WidgetKit/Widget.swift \
        Sources/WidgetKit/WidgetRegistry.swift \
        Sources/NotchUI/WidgetContentView.swift \
        Sources/NotchUI/NotchPillView.swift \
        Tests/WidgetKitTests/WidgetRegistryTests.swift
git commit -m "feat: add @MainActor to Widget protocol + WidgetRegistry, WidgetContentView scaffold"
```

---

## Task 2: NowPlayingMonitor + MediaWidget + MediaWidgetView

**Files:**
- Create: `Sources/Widgets/Media/NowPlayingMonitor.swift`
- Create: `Sources/Widgets/Media/MediaWidget.swift`
- Create: `Sources/NotchUI/Widgets/MediaWidgetView.swift`
- Create: `Tests/WidgetsTests/MediaWidgetTests.swift`

**Interfaces:**
- Consumes: `EventBus`, `AppEvent.nowPlayingChanged(NowPlayingInfo)`, `NowPlayingInfo`, `Widget` protocol
- Produces: `NowPlayingMonitor` (start/stop), `MediaWidget` (@Observable Widget), `MediaWidgetView`

- [ ] **Step 1: Write failing tests first**

```swift
// Tests/WidgetsTests/MediaWidgetTests.swift
import XCTest
@testable import NotchPro

@MainActor
final class MediaWidgetTests: XCTestCase {

    func test_initialState_isEmptyNowPlaying() {
        let bus = EventBus()
        let widget = MediaWidget(bus: bus)
        XCTAssertEqual(widget.currentInfo, .empty)
    }

    func test_nowPlayingChanged_updatesCurrentInfo() async {
        let bus = EventBus()
        let widget = MediaWidget(bus: bus)
        widget.activate()

        let expected = NowPlayingInfo(title: "Test Song", artist: "Test Artist", isPlaying: true)
        let expectation = XCTestExpectation(description: "currentInfo updated")

        Task { @MainActor in
            // wait for widget to reach suspension point
            await Task.yield()
            bus.publish(.nowPlayingChanged(expected))
        }

        // poll until updated or timeout
        let deadline = Date().addingTimeInterval(1.0)
        while widget.currentInfo != expected && Date() < deadline {
            await Task.yield()
        }
        XCTAssertEqual(widget.currentInfo, expected)
        expectation.fulfill()
        await fulfillment(of: [expectation], timeout: 1.5)
    }

    func test_deactivate_stopsReceivingEvents() async {
        let bus = EventBus()
        let widget = MediaWidget(bus: bus)
        widget.activate()
        await Task.yield()
        widget.deactivate()
        await Task.yield()

        let info = NowPlayingInfo(title: "After Stop", artist: "X", isPlaying: false)
        bus.publish(.nowPlayingChanged(info))
        await Task.yield()

        XCTAssertEqual(widget.currentInfo, .empty)
    }

    func test_widgetID_isMedia() {
        let bus = EventBus()
        let widget = MediaWidget(bus: bus)
        XCTAssertEqual(widget.id, .media)
    }

    func test_supportsExpandedPresentation_isTrue() {
        let bus = EventBus()
        let widget = MediaWidget(bus: bus)
        XCTAssertTrue(widget.supportsExpandedPresentation)
    }
}
```

- [ ] **Step 2: Run tests to verify they fail**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/MediaWidgetTests 2>&1 | grep -E "(error:|FAIL|passed)"
```

Expected: compile error — `MediaWidget` not found.

- [ ] **Step 3: Create NowPlayingMonitor**

```swift
// Sources/Widgets/Media/NowPlayingMonitor.swift
import Foundation

@MainActor
final class NowPlayingMonitor {
    private let bus: EventBus
    private var observer: NSObjectProtocol?

    init(bus: EventBus) {
        self.bus = bus
    }

    func start() {
        guard observer == nil else { return }
        let nc = DistributedNotificationCenter.default()
        observer = nc.addObserver(
            forName: NSNotification.Name("com.apple.Music.playerInfo"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                self?.handleNotification(notification)
            }
        }
    }

    func stop() {
        if let obs = observer {
            DistributedNotificationCenter.default().removeObserver(obs)
            observer = nil
        }
    }

    private func handleNotification(_ notification: Notification) {
        guard let info = notification.userInfo else { return }
        let title = info["Name"] as? String ?? ""
        let artist = info["Artist"] as? String ?? ""
        let state = info["Player State"] as? String ?? ""
        let isPlaying = state == "Playing"
        bus.publish(.nowPlayingChanged(NowPlayingInfo(title: title, artist: artist, isPlaying: isPlaying)))
    }
}
```

- [ ] **Step 4: Create MediaWidget**

```swift
// Sources/Widgets/Media/MediaWidget.swift
import Observation

@Observable
@MainActor
final class MediaWidget: Widget {
    let id: WidgetID = .media
    let preferredOrder: Int = 0
    let supportsExpandedPresentation: Bool = true

    private(set) var currentInfo: NowPlayingInfo = .empty

    private let bus: EventBus
    private var subscriptionTask: Task<Void, Never>?

    init(bus: EventBus) {
        self.bus = bus
    }

    func activate() {
        guard subscriptionTask == nil else { return }
        subscriptionTask = Task { [weak self] in
            guard let self else { return }
            for await event in self.bus.subscribe() {
                guard !Task.isCancelled else { return }
                if case .nowPlayingChanged(let info) = event {
                    self.currentInfo = info
                }
            }
        }
    }

    func deactivate() {
        subscriptionTask?.cancel()
        subscriptionTask = nil
        currentInfo = .empty
    }
}
```

- [ ] **Step 5: Create MediaWidgetView**

```swift
// Sources/NotchUI/Widgets/MediaWidgetView.swift
import SwiftUI

@MainActor
struct MediaWidgetView: View {
    let widget: MediaWidget

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: widget.currentInfo.isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 14))
                .foregroundColor(.white)

            VStack(alignment: .leading, spacing: 2) {
                Text(widget.currentInfo.title.isEmpty ? "Not Playing" : widget.currentInfo.title)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)

                if !widget.currentInfo.artist.isEmpty {
                    Text(widget.currentInfo.artist)
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.6))
                        .lineLimit(1)
                }
            }

            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}
```

- [ ] **Step 6: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/MediaWidgetTests 2>&1 | grep -E "(Test Suite|passed|FAIL|error:)"
```

Expected: `Test Suite 'MediaWidgetTests' passed`

- [ ] **Step 7: Commit**

```bash
git add Sources/Widgets/Media/NowPlayingMonitor.swift \
        Sources/Widgets/Media/MediaWidget.swift \
        Sources/NotchUI/Widgets/MediaWidgetView.swift \
        Tests/WidgetsTests/MediaWidgetTests.swift
git commit -m "feat: add NowPlayingMonitor, MediaWidget, MediaWidgetView"
```

---

## Task 3: CalendarWidget + CalendarWidgetView

**Files:**
- Create: `Sources/Widgets/Calendar/CalendarProviding.swift`
- Create: `Sources/Widgets/Calendar/SystemCalendarProvider.swift`
- Create: `Sources/Widgets/Calendar/CalendarWidget.swift`
- Create: `Sources/NotchUI/Widgets/CalendarWidgetView.swift`
- Create: `Tests/WidgetsTests/CalendarWidgetTests.swift`
- Modify: `NotchProApp/Info.plist` — add NSCalendarsUsageDescription

**Interfaces:**
- Consumes: `Widget` protocol, EventKit (SystemCalendarProvider only), IOKit.ps (battery level)
- Produces: `CalendarProviding`, `CalendarEvent`, `CalendarWidget` (with `batteryLevel: Int?`), `CalendarWidgetView`

- [ ] **Step 1: Add NSCalendarsUsageDescription to Info.plist**

Add inside the `<dict>` in `NotchProApp/Info.plist`:

```xml
<key>NSCalendarsUsageDescription</key>
<string>Notch Pro shows your upcoming events in the notch area.</string>
```

- [ ] **Step 2: Write failing tests**

```swift
// Tests/WidgetsTests/CalendarWidgetTests.swift
import XCTest
@testable import NotchPro

@MainActor
final class CalendarWidgetTests: XCTestCase {

    func test_initialState_isEmpty() {
        let widget = CalendarWidget(provider: MockCalendarProvider(granted: true, events: []))
        XCTAssertTrue(widget.upcomingEvents.isEmpty)
        XCTAssertEqual(widget.accessState, .notDetermined)
    }

    func test_activate_requestsAccess() async {
        let mock = MockCalendarProvider(granted: true, events: [])
        let widget = CalendarWidget(provider: mock)
        widget.activate()
        // give async load time to run
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertTrue(mock.accessRequested)
    }

    func test_accessGranted_loadsEvents() async {
        let events = [
            CalendarEvent(title: "Team Standup", startDate: Date().addingTimeInterval(3600))
        ]
        let mock = MockCalendarProvider(granted: true, events: events)
        let widget = CalendarWidget(provider: mock)
        widget.activate()
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(widget.upcomingEvents, events)
        XCTAssertEqual(widget.accessState, .granted)
    }

    func test_accessDenied_setsErrorState() async {
        let mock = MockCalendarProvider(granted: false, events: [])
        let widget = CalendarWidget(provider: mock)
        widget.activate()
        try? await Task.sleep(nanoseconds: 100_000_000)
        XCTAssertEqual(widget.accessState, .denied)
        XCTAssertTrue(widget.upcomingEvents.isEmpty)
    }

    func test_widgetID_isCalendar() {
        let widget = CalendarWidget(provider: MockCalendarProvider(granted: true, events: []))
        XCTAssertEqual(widget.id, .calendar)
    }

    func test_deactivate_doesNotCrash() {
        let widget = CalendarWidget(provider: MockCalendarProvider(granted: true, events: []))
        widget.activate()
        widget.deactivate()
    }
}

// MARK: - Mock

@MainActor
final class MockCalendarProvider: CalendarProviding {
    let grantedResult: Bool
    let eventsResult: [CalendarEvent]
    private(set) var accessRequested = false

    init(granted: Bool, events: [CalendarEvent]) {
        self.grantedResult = granted
        self.eventsResult = events
    }

    func requestAccess() async -> Bool {
        accessRequested = true
        return grantedResult
    }

    func upcomingEvents(limit: Int) async -> [CalendarEvent] {
        eventsResult
    }
}
```

- [ ] **Step 3: Create CalendarProviding protocol + CalendarEvent**

```swift
// Sources/Widgets/Calendar/CalendarProviding.swift
import Foundation

struct CalendarEvent: Sendable, Equatable {
    let title: String
    let startDate: Date
}

@MainActor
protocol CalendarProviding {
    func requestAccess() async -> Bool
    func upcomingEvents(limit: Int) async -> [CalendarEvent]
}
```

- [ ] **Step 4: Create SystemCalendarProvider**

```swift
// Sources/Widgets/Calendar/SystemCalendarProvider.swift
import EventKit

@MainActor
final class SystemCalendarProvider: CalendarProviding {
    private let store = EKEventStore()

    func requestAccess() async -> Bool {
        do {
            return try await store.requestFullAccessToEvents()
        } catch {
            return false
        }
    }

    func upcomingEvents(limit: Int) async -> [CalendarEvent] {
        let now = Date()
        let end = Calendar.current.date(byAdding: .day, value: 7, to: now) ?? now
        let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)
        let ekEvents = store.events(matching: predicate)
            .sorted { $0.startDate < $1.startDate }
            .prefix(limit)
        return ekEvents.map { CalendarEvent(title: $0.title ?? "", startDate: $0.startDate) }
    }
}
```

- [ ] **Step 5: Create CalendarWidget**

```swift
// Sources/Widgets/Calendar/CalendarWidget.swift
import Observation
import IOKit.ps

enum CalendarAccessState: Equatable, Sendable {
    case notDetermined
    case granted
    case denied
}

@Observable
@MainActor
final class CalendarWidget: Widget {
    let id: WidgetID = .calendar
    let preferredOrder: Int = 1
    let supportsExpandedPresentation: Bool = true

    private(set) var upcomingEvents: [CalendarEvent] = []
    private(set) var accessState: CalendarAccessState = .notDetermined

    private let provider: any CalendarProviding
    private var loadTask: Task<Void, Never>?

    init(provider: any CalendarProviding = SystemCalendarProvider()) {
        self.provider = provider
    }

    private(set) var batteryLevel: Int? = nil

    func activate() {
        batteryLevel = Self.readBatteryLevel()
        guard loadTask == nil else { return }
        loadTask = Task { [weak self] in
            guard let self else { return }
            let granted = await self.provider.requestAccess()
            guard !Task.isCancelled else { return }
            if granted {
                self.accessState = .granted
                self.upcomingEvents = await self.provider.upcomingEvents(limit: 5)
            } else {
                self.accessState = .denied
            }
        }
    }

    func deactivate() {
        loadTask?.cancel()
        loadTask = nil
        upcomingEvents = []
        accessState = .notDetermined
        batteryLevel = nil
    }

    private static func readBatteryLevel() -> Int? {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let list = IOPSCopyPowerSourcesList(info).takeRetainedValue() as [AnyObject]
        guard let source = list.first else { return nil }
        let desc = IOPSGetPowerSourceDescription(info, source as CFTypeRef).takeUnretainedValue() as! [String: Any]
        return desc[kIOPSCurrentCapacityKey as String] as? Int
    }
}
```

- [ ] **Step 6: Create CalendarWidgetView**

```swift
// Sources/NotchUI/Widgets/CalendarWidgetView.swift
import SwiftUI

@MainActor
struct CalendarWidgetView: View {
    let widget: CalendarWidget

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(Date(), style: .date)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.white.opacity(0.7))

                switch widget.accessState {
            case .denied:
                Text("Calendar access denied")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.4))
            case .notDetermined:
                Text("Loading…")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.4))
            case .granted:
                if widget.upcomingEvents.isEmpty {
                    Text("No upcoming events")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.4))
                } else {
                    ForEach(widget.upcomingEvents, id: \.startDate) { event in
                        HStack {
                            Text(event.title)
                                .font(.system(size: 10))
                                .foregroundColor(.white)
                                .lineLimit(1)
                            Spacer()
                            Text(event.startDate, style: .time)
                                .font(.system(size: 9))
                                .foregroundColor(.white.opacity(0.5))
                        }
                    }
                }
            }

            if let level = widget.batteryLevel {
                Divider().background(Color.white.opacity(0.15))
                HStack {
                    Image(systemName: batteryIcon(for: level))
                        .font(.system(size: 10))
                        .foregroundColor(level <= 20 ? .red : .white.opacity(0.6))
                    Text("\(level)%")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.6))
                    Spacer()
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func batteryIcon(for level: Int) -> String {
        switch level {
        case 76...: return "battery.100"
        case 51...: return "battery.75"
        case 26...: return "battery.50"
        case 11...: return "battery.25"
        default: return "battery.0"
        }
    }
}
```

- [ ] **Step 7: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/CalendarWidgetTests 2>&1 | grep -E "(Test Suite|passed|FAIL|error:)"
```

Expected: `Test Suite 'CalendarWidgetTests' passed`

- [ ] **Step 8: Commit**

```bash
git add Sources/Widgets/Calendar/CalendarProviding.swift \
        Sources/Widgets/Calendar/SystemCalendarProvider.swift \
        Sources/Widgets/Calendar/CalendarWidget.swift \
        Sources/NotchUI/Widgets/CalendarWidgetView.swift \
        Tests/WidgetsTests/CalendarWidgetTests.swift \
        NotchProApp/Info.plist
git commit -m "feat: add CalendarWidget + CalendarWidgetView with EventKit"
```

---

## Task 4: FileShelfWidget + FileShelfWidgetView

**Files:**
- Create: `Sources/Widgets/FileShelf/FileShelfWidget.swift`
- Create: `Sources/NotchUI/Widgets/FileShelfWidgetView.swift`
- Create: `Tests/WidgetsTests/FileShelfWidgetTests.swift`

**Interfaces:**
- Consumes: `Widget`, `EventBus`, `AppEvent.fileDropped(FileShelfItem)`, `FileShelfItem`
- Produces: `FileShelfWidget` (@Observable Widget), `FileShelfWidgetView`
- `FileShelfWidget.maxCapacity = 10`

- [ ] **Step 1: Write failing tests**

```swift
// Tests/WidgetsTests/FileShelfWidgetTests.swift
import XCTest
@testable import NotchPro

@MainActor
final class FileShelfWidgetTests: XCTestCase {

    func test_initialState_isEmpty() {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        XCTAssertTrue(widget.items.isEmpty)
    }

    func test_addItem_addsToList() {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        let item = FileShelfItem(id: UUID(), url: URL(fileURLWithPath: "/tmp/a.txt"), name: "a.txt")
        widget.addItem(item)
        XCTAssertEqual(widget.items.count, 1)
        XCTAssertEqual(widget.items.first?.name, "a.txt")
    }

    func test_addItem_exceedsCapacity_dropsOldest() {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        for i in 0..<11 {
            widget.addItem(FileShelfItem(id: UUID(), url: URL(fileURLWithPath: "/tmp/\(i).txt"), name: "\(i).txt"))
        }
        XCTAssertEqual(widget.items.count, 10)
        XCTAssertEqual(widget.items.last?.name, "10.txt")
        XCTAssertNil(widget.items.first(where: { $0.name == "0.txt" }), "oldest item should be dropped")
    }

    func test_removeItem_removesFromList() {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        let item = FileShelfItem(id: UUID(), url: URL(fileURLWithPath: "/tmp/b.txt"), name: "b.txt")
        widget.addItem(item)
        widget.removeItem(id: item.id)
        XCTAssertTrue(widget.items.isEmpty)
    }

    func test_fileDropped_event_addsItem() async {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        widget.activate()
        await Task.yield()

        let item = FileShelfItem(id: UUID(), url: URL(fileURLWithPath: "/tmp/c.txt"), name: "c.txt")
        bus.publish(.fileDropped(item))

        let deadline = Date().addingTimeInterval(1.0)
        while widget.items.isEmpty && Date() < deadline {
            await Task.yield()
        }
        XCTAssertEqual(widget.items.first?.name, "c.txt")
    }

    func test_widgetID_isFileShelf() {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        XCTAssertEqual(widget.id, .fileShelf)
    }

    func test_deactivate_doesNotCrash() {
        let bus = EventBus()
        let widget = FileShelfWidget(bus: bus)
        widget.activate()
        widget.deactivate()
    }
}
```

- [ ] **Step 2: Run tests to verify compile failure**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/FileShelfWidgetTests 2>&1 | grep -E "(error:|FAIL)"
```

Expected: compile error — `FileShelfWidget` not found.

- [ ] **Step 3: Create FileShelfWidget**

```swift
// Sources/Widgets/FileShelf/FileShelfWidget.swift
import Observation

@Observable
@MainActor
final class FileShelfWidget: Widget {
    let id: WidgetID = .fileShelf
    let preferredOrder: Int = 2
    let supportsExpandedPresentation: Bool = true

    static let maxCapacity = 10

    private(set) var items: [FileShelfItem] = []

    private let bus: EventBus
    private var subscriptionTask: Task<Void, Never>?

    init(bus: EventBus) {
        self.bus = bus
    }

    func activate() {
        guard subscriptionTask == nil else { return }
        subscriptionTask = Task { [weak self] in
            guard let self else { return }
            for await event in self.bus.subscribe() {
                guard !Task.isCancelled else { return }
                if case .fileDropped(let item) = event {
                    self.addItem(item)
                }
            }
        }
    }

    func deactivate() {
        subscriptionTask?.cancel()
        subscriptionTask = nil
    }

    func addItem(_ item: FileShelfItem) {
        items.append(item)
        if items.count > Self.maxCapacity {
            items.removeFirst()
        }
    }

    func removeItem(id: UUID) {
        items.removeAll { $0.id == id }
    }
}
```

- [ ] **Step 4: Create FileShelfWidgetView**

```swift
// Sources/NotchUI/Widgets/FileShelfWidgetView.swift
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct FileShelfWidgetView: View {
    let widget: FileShelfWidget
    @State private var isTargeted = false

    var body: some View {
        ZStack {
            if widget.items.isEmpty {
                Text("Drop files here")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.4))
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(widget.items) { item in
                            FileItemView(item: item) {
                                widget.removeItem(id: item.id)
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(Color.white.opacity(isTargeted ? 0.4 : 0), lineWidth: 1)
        )
        .onDrop(of: [UTType.fileURL], isTargeted: $isTargeted) { providers in
            for provider in providers {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { data, _ in
                    guard let data = data as? Data,
                          let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                    Task { @MainActor in
                        let item = FileShelfItem(id: UUID(), url: url, name: url.lastPathComponent)
                        widget.addItem(item)
                    }
                }
            }
            return true
        }
    }
}

@MainActor
private struct FileItemView: View {
    let item: FileShelfItem
    let onRemove: () -> Void

    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: "doc.fill")
                .font(.system(size: 18))
                .foregroundColor(.white.opacity(0.8))
            Text(item.name)
                .font(.system(size: 8))
                .foregroundColor(.white.opacity(0.6))
                .lineLimit(1)
                .frame(width: 48)
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            NSWorkspace.shared.open(item.url)
        }
        .contextMenu {
            Button("Remove") { onRemove() }
            Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
        }
    }
}
```

- [ ] **Step 5: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/FileShelfWidgetTests 2>&1 | grep -E "(Test Suite|passed|FAIL|error:)"
```

Expected: `Test Suite 'FileShelfWidgetTests' passed`

- [ ] **Step 6: Commit**

```bash
git add Sources/Widgets/FileShelf/FileShelfWidget.swift \
        Sources/NotchUI/Widgets/FileShelfWidgetView.swift \
        Tests/WidgetsTests/FileShelfWidgetTests.swift
git commit -m "feat: add FileShelfWidget + FileShelfWidgetView with drag-drop"
```

---

## Task 5: AIActionWidget + AIActionWidgetView

**Files:**
- Create: `Sources/Widgets/AIAction/AIActionWidget.swift`
- Create: `Sources/NotchUI/Widgets/AIActionWidgetView.swift`
- Create: `Tests/WidgetsTests/AIActionWidgetTests.swift`

**Interfaces:**
- Consumes: `Widget`, `EventBus`, `AppEvent.aiActionRequested`, `AppEvent.aiResultReady`, `AIActionID`, `AIActionResult`, `AIActionError`
- Produces: `AIActionWidgetState` enum, `AIActionWidget` (@Observable Widget), `AIActionWidgetView`
- `AIActionWidgetState.result(text:)` — `text` must never be logged

- [ ] **Step 1: Write failing tests**

```swift
// Tests/WidgetsTests/AIActionWidgetTests.swift
import XCTest
@testable import NotchPro

@MainActor
final class AIActionWidgetTests: XCTestCase {

    func test_initialState_isIdle() {
        let bus = EventBus()
        let widget = AIActionWidget(bus: bus)
        XCTAssertEqual(widget.state, .idle)
    }

    func test_aiActionRequested_setsLoadingState() async {
        let bus = EventBus()
        let widget = AIActionWidget(bus: bus)
        widget.activate()
        await Task.yield()

        bus.publish(.aiActionRequested(actionID: .summarize, clipboardSnapshot: "hello"))

        let deadline = Date().addingTimeInterval(1.0)
        while widget.state != .loading(actionID: .summarize) && Date() < deadline {
            await Task.yield()
        }
        XCTAssertEqual(widget.state, .loading(actionID: .summarize))
    }

    func test_aiResultReady_success_setsResultState() async {
        let bus = EventBus()
        let widget = AIActionWidget(bus: bus)
        widget.activate()
        await Task.yield()

        bus.publish(.aiResultReady(actionID: .explain, result: .success("Explanation text")))

        let deadline = Date().addingTimeInterval(1.0)
        while widget.state != .result(actionID: .explain, text: "Explanation text") && Date() < deadline {
            await Task.yield()
        }
        XCTAssertEqual(widget.state, .result(actionID: .explain, text: "Explanation text"))
    }

    func test_aiResultReady_failure_setsErrorState() async {
        let bus = EventBus()
        let widget = AIActionWidget(bus: bus)
        widget.activate()
        await Task.yield()

        bus.publish(.aiResultReady(actionID: .fixGrammar, result: .failure(.providerAuthFailed)))

        let deadline = Date().addingTimeInterval(1.0)
        let expected = AIActionWidgetState.error(actionID: .fixGrammar, error: .providerAuthFailed)
        while widget.state != expected && Date() < deadline {
            await Task.yield()
        }
        XCTAssertEqual(widget.state, expected)
    }

    func test_widgetID_isAIAction() {
        let bus = EventBus()
        let widget = AIActionWidget(bus: bus)
        XCTAssertEqual(widget.id, .aiAction)
    }

    func test_deactivate_cancelsSubscription_stateBecomesIdle() {
        let bus = EventBus()
        let widget = AIActionWidget(bus: bus)
        widget.activate()
        widget.deactivate()
        XCTAssertEqual(widget.state, .idle)
    }
}
```

- [ ] **Step 2: Run tests to verify compile failure**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/AIActionWidgetTests 2>&1 | grep -E "(error:|FAIL)"
```

Expected: compile error — `AIActionWidget` not found.

- [ ] **Step 3: Create AIActionWidget**

```swift
// Sources/Widgets/AIAction/AIActionWidget.swift
import Observation

enum AIActionWidgetState: Equatable, Sendable {
    case idle
    case loading(actionID: AIActionID)
    case result(actionID: AIActionID, text: String) // text must never be logged
    case error(actionID: AIActionID, error: AIActionError)
}

@Observable
@MainActor
final class AIActionWidget: Widget {
    let id: WidgetID = .aiAction
    let preferredOrder: Int = 3
    let supportsExpandedPresentation: Bool = true

    private(set) var state: AIActionWidgetState = .idle

    private let bus: EventBus
    private var subscriptionTask: Task<Void, Never>?

    init(bus: EventBus) {
        self.bus = bus
    }

    func activate() {
        guard subscriptionTask == nil else { return }
        subscriptionTask = Task { [weak self] in
            guard let self else { return }
            for await event in self.bus.subscribe() {
                guard !Task.isCancelled else { return }
                switch event {
                case .aiActionRequested(let actionID, _):
                    self.state = .loading(actionID: actionID)
                case .aiResultReady(let actionID, let result):
                    switch result {
                    case .success(let text):
                        // text displayed in UI only, never logged
                        self.state = .result(actionID: actionID, text: text)
                    case .failure(let error):
                        self.state = .error(actionID: actionID, error: error)
                    }
                default:
                    break
                }
            }
        }
    }

    func deactivate() {
        subscriptionTask?.cancel()
        subscriptionTask = nil
        state = .idle
    }
}
```

- [ ] **Step 4: Create AIActionWidgetView**

```swift
// Sources/NotchUI/Widgets/AIActionWidgetView.swift
import SwiftUI

@MainActor
struct AIActionWidgetView: View {
    let widget: AIActionWidget

    var body: some View {
        Group {
            switch widget.state {
            case .idle:
                Text("Paste text + press hotkey")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.4))

            case .loading(let actionID):
                HStack(spacing: 6) {
                    ProgressView()
                        .scaleEffect(0.6)
                        .tint(.white)
                    Text(actionID.rawValue.capitalized + "…")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.7))
                }

            case .result(_, let text):
                ScrollView {
                    Text(text)
                        .font(.system(size: 10))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

            case .error(_, let error):
                HStack(spacing: 6) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 10))
                        .foregroundColor(.yellow)
                    Text(errorMessage(for: error))
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.7))
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func errorMessage(for error: AIActionError) -> String {
        switch error {
        case .licenseRequired: return "Upgrade to Pro"
        case .networkUnreachable: return "Network error"
        case .providerRateLimit: return "Rate limited — try later"
        case .providerAuthFailed: return "Check API key in Settings"
        case .clipboardEmpty: return "Clipboard is empty"
        case .clipboardAccessDenied: return "Clipboard access denied"
        }
    }
}
```

- [ ] **Step 5: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  -only-testing:NotchProTests/AIActionWidgetTests 2>&1 | grep -E "(Test Suite|passed|FAIL|error:)"
```

Expected: `Test Suite 'AIActionWidgetTests' passed`

- [ ] **Step 6: Run full suite to check regressions**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  2>&1 | grep -E "(Test Suite.*passed|FAIL|error:)"
```

Expected: all suites pass.

- [ ] **Step 7: Commit**

```bash
git add Sources/Widgets/AIAction/AIActionWidget.swift \
        Sources/NotchUI/Widgets/AIActionWidgetView.swift \
        Tests/WidgetsTests/AIActionWidgetTests.swift
git commit -m "feat: add AIActionWidget + AIActionWidgetView"
```

---

## Task 6: Wire widgets into app + update WidgetContentView with real views

**Files:**
- Modify: `Sources/NotchCore/AppState.swift` — add typed widget refs
- Modify: `Sources/NotchUI/WidgetContentView.swift` — swap stubs for real widget views
- Modify: `Sources/NotchUI/HUDHostView.swift` — accept + pass widget models
- Modify: `NotchProApp/main.swift` — create widgets, register, start NowPlayingMonitor

**Interfaces:**
- Consumes: All widget types from Tasks 2-5, WidgetRegistry, NowPlayingMonitor

- [ ] **Step 1: Update AppState with typed widget refs**

```swift
// Sources/NotchCore/AppState.swift
import Observation
import AppKit

enum HUDPresentation: Equatable, Sendable {
    case pill
    case expanded(WidgetID)
}

@Observable
@MainActor
final class AppState {
    private(set) var notchGeometry: NotchGeometry = .fallback
    var hudPresentation: HUDPresentation = .pill
    private(set) var licenseState: LicenseState = .unlicensed

    // Set by main.swift after widget creation; optional for testability
    var mediaWidget: MediaWidget?
    var calendarWidget: CalendarWidget?
    var fileShelfWidget: FileShelfWidget?
    var aiActionWidget: AIActionWidget?

    func update(geometry: NotchGeometry) {
        notchGeometry = geometry
    }

    func update(licenseState: LicenseState) {
        self.licenseState = licenseState
    }
}
```

- [ ] **Step 2: Update WidgetContentView with real widget views**

```swift
// Sources/NotchUI/WidgetContentView.swift
import SwiftUI

@MainActor
struct WidgetContentView: View {
    let appState: AppState

    var body: some View {
        if case .expanded(let widgetID) = appState.hudPresentation {
            expandedContent(for: widgetID)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private func expandedContent(for id: WidgetID) -> some View {
        switch id {
        case .media:
            if let widget = appState.mediaWidget {
                MediaWidgetView(widget: widget)
            } else {
                EmptyView()
            }
        case .calendar:
            if let widget = appState.calendarWidget {
                CalendarWidgetView(widget: widget)
            } else {
                EmptyView()
            }
        case .fileShelf:
            if let widget = appState.fileShelfWidget {
                FileShelfWidgetView(widget: widget)
            } else {
                EmptyView()
            }
        case .aiAction:
            if let widget = appState.aiActionWidget {
                AIActionWidgetView(widget: widget)
            } else {
                EmptyView()
            }
        case .notifications, .liveActivity:
            EmptyView()
        }
    }
}
```

- [ ] **Step 3: Add expand/collapse methods to NotchWindowController**

The panel must grow downward when a widget expands. On macOS (bottom-left origin), "growing down" means decreasing `origin.y` and increasing `height`. The expanded area height is 200pt.

```swift
// Sources/NotchCore/NotchWindowController.swift — add these two methods

static let expandedContentHeight: CGFloat = 200

func expand(notchGeometry: NotchGeometry) {
    var frame = notchGeometry.frame
    frame.origin.y -= Self.expandedContentHeight
    frame.size.height += Self.expandedContentHeight
    panel.setFrame(frame, display: true, animate: true)
    panel.level = .screenSaver
}

func collapse(notchGeometry: NotchGeometry) {
    panel.setFrame(notchGeometry.frame, display: true, animate: true)
    panel.level = .screenSaver
}
```

Also update `NotchPillView.swift` so the expanded height matches:

```swift
// in pillHeight computed property, change expanded case:
case .expanded: return NotchWindowController.expandedContentHeight
```

- [ ] **Step 4: Update main.swift**

`withObservationTracking` (from the Observation framework) watches `appState.hudPresentation` changes outside SwiftUI and drives window resize. It fires once per change and must be re-registered after each firing.

```swift
// NotchProApp/main.swift
import AppKit
import Observation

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

        eventTask = Task { @MainActor in
            for await event in bus.subscribe() {
                if case .displayConfigChanged = event {
                    controller.update(geometry: appState.notchGeometry)
                }
            }
        }

        // Observe hudPresentation changes to resize the panel
        observePresentation(controller: controller)
    }

    private func observePresentation(controller: NotchWindowController) {
        withObservationTracking {
            _ = appState.hudPresentation
        } onChange: { [weak self, weak controller] in
            Task { @MainActor [weak self, weak controller] in
                guard let self, let controller else { return }
                switch self.appState.hudPresentation {
                case .pill:
                    controller.collapse(notchGeometry: self.appState.notchGeometry)
                case .expanded:
                    controller.expand(notchGeometry: self.appState.notchGeometry)
                }
                self.observePresentation(controller: controller)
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
```

- [ ] **Step 5: Build**

```bash
xcodebuild build -scheme NotchPro -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO 2>&1 | tail -5
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 6: Run full suite**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  2>&1 | grep -E "(Test Suite.*passed|FAIL|error:)"
```

Expected: all test suites pass.

- [ ] **Step 7: Run smoke gate**

```bash
bash scripts/build-smoke.sh
```

Expected: exit 0.

- [ ] **Step 8: Commit**

```bash
git add Sources/NotchCore/AppState.swift \
        Sources/NotchUI/WidgetContentView.swift \
        NotchProApp/main.swift
git commit -m "feat: wire MediaWidget, CalendarWidget, FileShelfWidget, AIActionWidget into app"
```
