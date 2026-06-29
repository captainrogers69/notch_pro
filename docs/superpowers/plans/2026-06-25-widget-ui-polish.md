# Widget UI Polish & Navigation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace placeholder widget views with a real notch HUD — tab navigation between all four widgets, album art + playback controls in MediaWidget, and polished layouts for Calendar, FileShelf, and AIAction.

**Architecture:** Three independent passes over the view layer. Task 1 adds `HUDTabBar` and restructures `NotchPillView` so the expanded HUD has a grip area, widget content area, and bottom tab bar. Task 2 extends `NowPlayingInfo` with optional artwork data, adds Spotify support to `NowPlayingMonitor`, and redesigns `MediaWidgetView` with album art and media-key controls. Task 3 polishes the remaining three widget views (no model changes needed).

**Tech Stack:** Swift 5.9, SwiftUI, AppKit, `@Observable`, `NSWorkspace`, `CGEventPost` for media keys, `DistributedNotificationCenter`

## Global Constraints

- macOS 14.0+ deployment target; Swift 5.9; `SWIFT_STRICT_CONCURRENCY = complete`
- All new types: `@MainActor` where they touch AppKit/SwiftUI
- `clipboardSnapshot` and AI result text: NEVER logged at any level
- No `com.apple.security.app-sandbox` entitlement — no sandbox restrictions
- No new third-party dependencies
- `xcodegen generate` must be run after adding any new `.swift` file (project uses explicit file references, not globs)
- All test classes that touch `@MainActor` types must be annotated `@MainActor`
- Build command: `xcodebuild build -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES`
- Test command: `xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES`

## File Map

**Task 1 — Widget Navigation:**
- Create: `Sources/NotchUI/HUDTabBar.swift` — bottom tab strip with 4 widget icons + X close button
- Modify: `Sources/NotchUI/NotchPillView.swift` — restructure expanded state to use VStack with grip / content / tabbar zones
- No new test file needed (SwiftUI view; build + visual verification)

**Task 2 — MediaWidget Polish:**
- Modify: `Sources/NotchCore/AppEvent.swift` — add `artworkData: Data? = nil` to `NowPlayingInfo`
- Modify: `Sources/Widgets/Media/NowPlayingMonitor.swift` — extract artwork from Apple Music notification, add Spotify listener
- Modify: `Sources/NotchUI/Widgets/MediaWidgetView.swift` — full redesign: album art + title/artist + prev/play/next controls
- Modify: `Tests/WidgetsTests/MediaWidgetTests.swift` — update `NowPlayingInfo` constructions that will break when artworkData is added (they won't break since it has a default, but add artwork-specific tests)

**Task 3 — Calendar, FileShelf, AIAction Polish:**
- Modify: `Sources/NotchUI/Widgets/CalendarWidgetView.swift` — color dot per event, relative time ("in 15m")
- Modify: `Sources/NotchUI/Widgets/FileShelfWidgetView.swift` — real file icons via `NSWorkspace`, better empty state
- Modify: `Sources/NotchUI/Widgets/AIActionWidgetView.swift` — copy-to-clipboard button on result state

---

## Task 1: Widget Navigation & HUD Layout Redesign

**Files:**
- Create: `Sources/NotchUI/HUDTabBar.swift`
- Modify: `Sources/NotchUI/NotchPillView.swift`

**Interfaces:**
- Consumes: `AppState.hudPresentation: HUDPresentation`, `NotchWindowController.expandedContentHeight: CGFloat = 200`, `WidgetID` cases `.media/.calendar/.fileShelf/.aiAction`
- Produces: `HUDTabBar(currentWidget:onSelect:onClose:)` used by `NotchPillView`

**Context:** The HUD panel when expanded is 32px (original notch height) + 200px (added by `expand()`) = 232px tall. `NotchPillView` currently draws a centered 200×200 black rectangle inside this 232px panel — it floats 16px from top and bottom. The redesign: a full-height black background with three zones stacked from top: 32px grip → 164px content → 36px tab bar (32+164+36 = 232).

- [ ] **Step 1: Create `Sources/NotchUI/HUDTabBar.swift`**

```swift
import SwiftUI

@MainActor
struct HUDTabBar: View {
    let currentWidget: WidgetID
    let onSelect: (WidgetID) -> Void
    let onClose: () -> Void

    private let tabs: [(WidgetID, String)] = [
        (.media,     "music.note"),
        (.calendar,  "calendar"),
        (.fileShelf, "tray.fill"),
        (.aiAction,  "sparkles"),
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(tabs, id: \.0) { (id, icon) in
                Button { onSelect(id) } label: {
                    Image(systemName: icon)
                        .font(.system(size: 13))
                        .foregroundColor(currentWidget == id ? .white : .white.opacity(0.35))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .buttonStyle(.plain)
            }
            Spacer()
            Button { onClose() } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.35))
                    .padding(.trailing, 14)
                    .frame(maxHeight: .infinity)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
    }
}
```

- [ ] **Step 2: Run xcodegen to register the new file**

```bash
cd /path/to/notch_pro && xcodegen generate
```
Expected: `✔ Generated: NotchPro.xcodeproj`

- [ ] **Step 3: Rewrite `Sources/NotchUI/NotchPillView.swift`**

Replace the entire file with:

```swift
import SwiftUI

private let kTabBarHeight: CGFloat = 36
// Total expanded panel height = 32 (notch) + NotchWindowController.expandedContentHeight
// Widget content zone = expandedContentHeight - kTabBarHeight

@MainActor
struct NotchPillView: View {
    @State private var isHovered = false
    @State private var lastWidget: WidgetID = .media
    let appState: AppState

    var body: some View {
        Group {
            switch appState.hudPresentation {
            case .pill:
                pillContent
            case .expanded(let id):
                expandedContent(widgetID: id)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Pill State

    private var pillContent: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.black)
                .frame(
                    width: isHovered ? 160 : 126,
                    height: isHovered ? 36 : 32
                )
                .animation(.spring(response: 0.2, dampingFraction: 0.75), value: isHovered)

            Image(systemName: "diamond.fill")
                .font(.system(size: 8))
                .foregroundColor(.white.opacity(0.35))
        }
        .onHover { hovering in isHovered = hovering }
        .onTapGesture {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                appState.hudPresentation = .expanded(lastWidget)
            }
        }
    }

    // MARK: - Expanded State

    private func expandedContent(widgetID: WidgetID) -> some View {
        VStack(spacing: 0) {
            // Grip zone — 32px, matches original notch height, tap to collapse
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: 32)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        appState.hudPresentation = .pill
                    }
                }

            // Widget content zone
            WidgetContentView(appState: appState)
                .frame(maxWidth: .infinity)
                .frame(height: NotchWindowController.expandedContentHeight - kTabBarHeight)

            // Tab bar zone
            HUDTabBar(
                currentWidget: widgetID,
                onSelect: { id in
                    lastWidget = id
                    appState.hudPresentation = .expanded(id)
                },
                onClose: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        appState.hudPresentation = .pill
                    }
                }
            )
            .frame(height: kTabBarHeight)
        }
        .background(
            RoundedRectangle(cornerRadius: appState.notchGeometry.hasPhysicalNotch ? 0 : 12)
                .fill(Color.black)
        )
        .frame(
            width: appState.notchGeometry.frame.width,
            height: NotchWindowController.expandedContentHeight + 32
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
```

- [ ] **Step 4: Build and verify no errors**

```bash
xcodebuild build -scheme NotchPro -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | tail -5
```
Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 5: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | \
  grep -E "(Test Suite 'All tests'|passed|FAIL)" | tail -5
```
Expected: `Test Suite 'All tests' passed`

- [ ] **Step 6: Commit**

```bash
git add Sources/NotchUI/HUDTabBar.swift Sources/NotchUI/NotchPillView.swift NotchPro.xcodeproj/project.pbxproj
git commit -m "feat: add HUDTabBar widget navigation, restructure expanded HUD layout"
```

---

## Task 2: MediaWidget Polish — Album Art + Playback Controls

**Files:**
- Modify: `Sources/NotchCore/AppEvent.swift`
- Modify: `Sources/Widgets/Media/NowPlayingMonitor.swift`
- Modify: `Sources/NotchUI/Widgets/MediaWidgetView.swift`
- Modify: `Tests/WidgetsTests/MediaWidgetTests.swift`

**Interfaces:**
- Consumes: `NowPlayingInfo` (will gain `artworkData: Data? = nil`)
- Produces: updated `NowPlayingInfo`, updated `NowPlayingMonitor` (two observers), redesigned `MediaWidgetView`

**Context:** The expanded widget content zone (Task 1) is `expandedContentHeight - kTabBarHeight = 200 - 36 = 164px` tall. `MediaWidgetView` fills this. The layout: 56×56 album art on the left, track info + controls on the right.

Playback controls use `CGEventPost` with `NSEvent.otherEvent(with: .systemDefined ...)` to send system media key events — this works on non-sandboxed macOS apps without Accessibility permission. Key codes: play/pause = 16, next = 17, previous = 18 (NX_KEYTYPE values).

- [ ] **Step 1: Add `artworkData` to `NowPlayingInfo` in `Sources/NotchCore/AppEvent.swift`**

Find the `NowPlayingInfo` struct and replace it. Use a custom init with a default value so **all existing call sites continue to compile unchanged**:

```swift
struct NowPlayingInfo: Sendable, Equatable {
    let title: String
    let artist: String
    let isPlaying: Bool
    let artworkData: Data?

    init(title: String, artist: String, isPlaying: Bool, artworkData: Data? = nil) {
        self.title = title
        self.artist = artist
        self.isPlaying = isPlaying
        self.artworkData = artworkData
    }

    static let empty = NowPlayingInfo(title: "", artist: "", isPlaying: false)
}
```

No existing call sites need to change — the `artworkData` parameter defaults to `nil`.

- [ ] **Step 2: Add artwork tests to `Tests/WidgetsTests/MediaWidgetTests.swift`**

Add two new tests at the bottom of the `MediaWidgetTests` class (existing tests are untouched):

```swift
func test_nowPlayingInfo_withArtwork_equalsSameData() {
    let data = Data([0x89, 0x50, 0x4E, 0x47])
    let a = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, artworkData: data)
    let b = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, artworkData: data)
    XCTAssertEqual(a, b)
}

func test_nowPlayingInfo_differentArtwork_notEqual() {
    let a = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, artworkData: Data([0x01]))
    let b = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, artworkData: Data([0x02]))
    XCTAssertNotEqual(a, b)
}
```

- [ ] **Step 3: Rewrite `Sources/Widgets/Media/NowPlayingMonitor.swift`**

Replace the entire file:

```swift
import AppKit

@MainActor
final class NowPlayingMonitor {
    private let bus: EventBus
    private var observerMusic: NSObjectProtocol?
    private var observerSpotify: NSObjectProtocol?

    init(bus: EventBus) {
        self.bus = bus
    }

    func start() {
        guard observerMusic == nil else { return }
        let nc = DistributedNotificationCenter.default()

        observerMusic = nc.addObserver(
            forName: NSNotification.Name("com.apple.Music.playerInfo"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                self?.handleAppleMusicNotification(notification)
            }
        }

        observerSpotify = nc.addObserver(
            forName: NSNotification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in
                self?.handleSpotifyNotification(notification)
            }
        }
    }

    func stop() {
        let nc = DistributedNotificationCenter.default()
        if let obs = observerMusic { nc.removeObserver(obs) }
        if let obs = observerSpotify { nc.removeObserver(obs) }
        observerMusic = nil
        observerSpotify = nil
    }

    private func handleAppleMusicNotification(_ notification: Notification) {
        guard let info = notification.userInfo else { return }
        let title = info["Name"] as? String ?? ""
        let artist = info["Artist"] as? String ?? ""
        let state = info["Player State"] as? String ?? ""
        let artworkData = info["artworkData"] as? Data
        bus.publish(.nowPlayingChanged(NowPlayingInfo(
            title: title,
            artist: artist,
            isPlaying: state == "Playing",
            artworkData: artworkData
        )))
    }

    private func handleSpotifyNotification(_ notification: Notification) {
        guard let info = notification.userInfo else { return }
        let title = info["Track Name"] as? String ?? ""
        let artist = info["Artist Name"] as? String ?? ""
        let state = info["Player State"] as? String ?? ""
        bus.publish(.nowPlayingChanged(NowPlayingInfo(
            title: title,
            artist: artist,
            isPlaying: state == "Playing",
            artworkData: nil
        )))
    }
}
```

- [ ] **Step 4: Rewrite `Sources/NotchUI/Widgets/MediaWidgetView.swift`**

Replace the entire file:

```swift
import AppKit
import SwiftUI

@MainActor
struct MediaWidgetView: View {
    let widget: MediaWidget

    var body: some View {
        HStack(spacing: 12) {
            artworkView
            trackInfoAndControls
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    // MARK: - Album Art

    @ViewBuilder
    private var artworkView: some View {
        if let data = widget.currentInfo.artworkData,
           let nsImage = NSImage(data: data) {
            Image(nsImage: nsImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8))
        } else {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.white.opacity(0.07))
                .frame(width: 56, height: 56)
                .overlay(
                    Image(systemName: "music.note")
                        .font(.system(size: 22))
                        .foregroundColor(.white.opacity(0.2))
                )
        }
    }

    // MARK: - Track Info + Controls

    private var trackInfoAndControls: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(widget.currentInfo.title.isEmpty ? "Not Playing" : widget.currentInfo.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(1)

            Text(widget.currentInfo.artist.isEmpty ? " " : widget.currentInfo.artist)
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.5))
                .lineLimit(1)

            Spacer(minLength: 0)

            controlsRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var controlsRow: some View {
        HStack(spacing: 18) {
            mediaButton("backward.fill") { sendMediaKey(18) }
            mediaButton(widget.currentInfo.isPlaying ? "pause.fill" : "play.fill") { sendMediaKey(16) }
            mediaButton("forward.fill") { sendMediaKey(17) }
        }
    }

    private func mediaButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14))
                .foregroundColor(.white.opacity(0.85))
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Media Key Injection

    // Sends a system media key event via CGEventPost.
    // Works on non-sandboxed macOS without Accessibility permission.
    // NX_KEYTYPE_PLAY = 16, NX_KEYTYPE_NEXT = 17, NX_KEYTYPE_PREVIOUS = 18
    private func sendMediaKey(_ keyType: Int32) {
        func post(down: Bool) {
            NSEvent.otherEvent(
                with: .systemDefined,
                location: .zero,
                modifierFlags: .init(rawValue: down ? 0xa00 : 0xb00),
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: 0,
                context: nil,
                subtype: 8,
                data1: Int((keyType << 16) | (down ? 0xa00 : 0xb00)),
                data2: -1
            )?.cgEvent?.post(tap: .cgAnnotatedSessionEventTap)
        }
        post(down: true)
        post(down: false)
    }
}
```

- [ ] **Step 5: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES \
  -only-testing:NotchProTests/MediaWidgetTests 2>&1 | \
  grep -E "(Test Suite|passed|FAIL|error:)" | tail -10
```
Expected: `Test Suite 'MediaWidgetTests' passed` — 7 tests (5 existing + 2 new artwork tests)

- [ ] **Step 6: Run full test suite**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | \
  grep -E "(Test Suite 'All tests'|passed|FAIL)" | tail -5
```
Expected: `Test Suite 'All tests' passed`

- [ ] **Step 7: Commit**

```bash
git add Sources/NotchCore/AppEvent.swift \
        Sources/Widgets/Media/NowPlayingMonitor.swift \
        Sources/NotchUI/Widgets/MediaWidgetView.swift \
        Tests/WidgetsTests/MediaWidgetTests.swift
git commit -m "feat: album art + playback controls in MediaWidget, add Spotify support to NowPlayingMonitor"
```

---

## Task 3: Calendar, FileShelf, AIAction View Polish

**Files:**
- Modify: `Sources/NotchUI/Widgets/CalendarWidgetView.swift`
- Modify: `Sources/NotchUI/Widgets/FileShelfWidgetView.swift`
- Modify: `Sources/NotchUI/Widgets/AIActionWidgetView.swift`

**Interfaces:**
- Consumes: `CalendarWidget.upcomingEvents: [CalendarEvent]` where `CalendarEvent` has `title: String`, `startDate: Date`; `FileShelfWidget.items: [FileShelfItem]`; `AIActionWidgetState` cases
- Produces: polished views — no interface changes

**Context:** All three widget views live in `Sources/NotchUI/Widgets/`. Their data models are unchanged. No new files, so no `xcodegen generate` needed.

- [ ] **Step 1: Rewrite `Sources/NotchUI/Widgets/CalendarWidgetView.swift`**

Changes from current: colored dot (`.blue`) per event, relative time label ("in 15m" / "in 2h"), better section header, battery bar at bottom.

Replace the entire file:

```swift
import SwiftUI

@MainActor
struct CalendarWidgetView: View {
    let widget: CalendarWidget

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider().background(Color.white.opacity(0.1)).padding(.vertical, 6)
            content
            Spacer(minLength: 0)
            if let level = widget.batteryLevel {
                batteryRow(level: level)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        HStack {
            Text(Date(), format: .dateTime.weekday(.wide).month().day())
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white)
            Spacer()
        }
    }

    @ViewBuilder
    private var content: some View {
        switch widget.accessState {
        case .denied:
            Text("Calendar access denied")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.35))
        case .notDetermined:
            Text("Loading…")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.35))
        case .granted:
            if widget.upcomingEvents.isEmpty {
                Text("No upcoming events")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.35))
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(widget.upcomingEvents, id: \.startDate) { event in
                        eventRow(event)
                    }
                }
            }
        }
    }

    private func eventRow(_ event: CalendarEvent) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Color.blue)
                .frame(width: 6, height: 6)
            Text(event.title)
                .font(.system(size: 11))
                .foregroundColor(.white)
                .lineLimit(1)
            Spacer()
            Text(relativeTime(for: event.startDate))
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.45))
                .lineLimit(1)
        }
    }

    private func batteryRow(level: Int) -> some View {
        HStack(spacing: 6) {
            Image(systemName: batteryIcon(for: level))
                .font(.system(size: 10))
                .foregroundColor(level <= 20 ? .red : .white.opacity(0.4))
            Text("\(level)%")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.4))
            Spacer()
        }
        .padding(.top, 4)
    }

    private func relativeTime(for date: Date) -> String {
        let seconds = date.timeIntervalSinceNow
        guard seconds > 0 else {
            return date.formatted(.dateTime.hour().minute())
        }
        let minutes = Int(seconds / 60)
        if minutes < 60 {
            return "in \(minutes)m"
        } else {
            let hours = minutes / 60
            return "in \(hours)h"
        }
    }

    private func batteryIcon(for level: Int) -> String {
        switch level {
        case 76...: return "battery.100"
        case 51...: return "battery.75"
        case 26...: return "battery.50"
        case 11...: return "battery.25"
        default:    return "battery.0"
        }
    }
}
```

- [ ] **Step 2: Rewrite `Sources/NotchUI/Widgets/FileShelfWidgetView.swift`**

Changes from current: use `NSWorkspace.shared.icon(forFile:)` loaded via `.task(id:)` for real file icons; better empty state with dashed border.

Replace the entire file:

```swift
import AppKit
import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct FileShelfWidgetView: View {
    let widget: FileShelfWidget
    @State private var isTargeted = false

    var body: some View {
        ZStack {
            if widget.items.isEmpty {
                emptyState
            } else {
                itemGrid
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(
            RoundedRectangle(cornerRadius: 8)
                .stroke(
                    style: StrokeStyle(lineWidth: 1, dash: [4, 3])
                )
                .foregroundColor(.white.opacity(isTargeted ? 0.5 : 0))
        )
        .animation(.easeInOut(duration: 0.15), value: isTargeted)
        .onDrop(of: [UTType.fileURL], isTargeted: $isTargeted) { providers in
            for provider in providers {
                provider.loadItem(
                    forTypeIdentifier: UTType.fileURL.identifier,
                    options: nil
                ) { data, _ in
                    guard let data = data as? Data,
                          let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                    Task { @MainActor in
                        widget.addItem(FileShelfItem(id: UUID(), url: url, name: url.lastPathComponent))
                    }
                }
            }
            return true
        }
    }

    private var emptyState: some View {
        VStack(spacing: 6) {
            Image(systemName: "arrow.down.to.line")
                .font(.system(size: 20))
                .foregroundColor(.white.opacity(0.2))
            Text("Drop files here")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.3))
        }
    }

    private var itemGrid: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(widget.items) { item in
                    FileItemView(item: item) {
                        widget.removeItem(id: item.id)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }
}

@MainActor
private struct FileItemView: View {
    let item: FileShelfItem
    let onRemove: () -> Void
    @State private var icon: NSImage?

    var body: some View {
        VStack(spacing: 4) {
            Group {
                if let icon {
                    Image(nsImage: icon)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                } else {
                    Image(systemName: "doc.fill")
                        .font(.system(size: 28))
                        .foregroundColor(.white.opacity(0.5))
                }
            }
            .frame(width: 40, height: 40)

            Text(item.name)
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.6))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(width: 52)
        }
        .contentShape(Rectangle())
        .task(id: item.url) {
            icon = NSWorkspace.shared.icon(forFile: item.url.path)
        }
        .onTapGesture(count: 2) {
            NSWorkspace.shared.open(item.url)
        }
        .contextMenu {
            Button("Open") { NSWorkspace.shared.open(item.url) }
            Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([item.url]) }
            Divider()
            Button("Remove", role: .destructive) { onRemove() }
        }
    }
}
```

- [ ] **Step 3: Rewrite `Sources/NotchUI/Widgets/AIActionWidgetView.swift`**

Changes from current: copy-to-clipboard button on result state; better padding in result area; "New" button to reset to idle.

Replace the entire file:

```swift
import AppKit
import SwiftUI

@MainActor
struct AIActionWidgetView: View {
    let widget: AIActionWidget

    var body: some View {
        Group {
            switch widget.state {
            case .idle:
                idleView
            case .loading(let actionID):
                loadingView(actionID: actionID)
            case .result(let actionID, let text):
                resultView(actionID: actionID, text: text)
            case .error(let actionID, let error):
                errorView(actionID: actionID, error: error)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - States

    private var idleView: some View {
        VStack(spacing: 6) {
            Image(systemName: "sparkles")
                .font(.system(size: 20))
                .foregroundColor(.white.opacity(0.2))
            Text("Copy text, then press a hotkey")
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.35))
                .multilineTextAlignment(.center)
        }
        .padding(14)
    }

    private func loadingView(actionID: AIActionID) -> some View {
        HStack(spacing: 8) {
            ProgressView()
                .scaleEffect(0.65)
                .tint(.white)
            Text(actionLabel(for: actionID))
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.7))
        }
        .padding(14)
    }

    private func resultView(actionID: AIActionID, text: String) -> some View {
        VStack(spacing: 0) {
            ScrollView {
                Text(text)
                    .font(.system(size: 11))
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.top, 10)
                    .textSelection(.enabled)
            }
            .frame(maxHeight: .infinity)

            Divider().background(Color.white.opacity(0.08))

            HStack(spacing: 12) {
                Button {
                    widget.resetToIdle()
                } label: {
                    Text("New")
                        .font(.system(size: 10))
                        .foregroundColor(.white.opacity(0.45))
                }
                .buttonStyle(.plain)

                Spacer()

                Button {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 10))
                        Text("Copy")
                            .font(.system(size: 10))
                    }
                    .foregroundColor(.white.opacity(0.6))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
        }
    }

    private func errorView(actionID: AIActionID, error: AIActionError) -> some View {
        VStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 18))
                .foregroundColor(.yellow.opacity(0.7))
            Text(errorMessage(for: error))
                .font(.system(size: 11))
                .foregroundColor(.white.opacity(0.65))
                .multilineTextAlignment(.center)
            Button {
                widget.resetToIdle()
            } label: {
                Text("Dismiss")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.4))
            }
            .buttonStyle(.plain)
        }
        .padding(14)
    }

    // MARK: - Helpers

    private func actionLabel(for id: AIActionID) -> String {
        switch id {
        case .summarize:    return "Summarizing…"
        case .explain:      return "Explaining…"
        case .fixGrammar:   return "Fixing grammar…"
        case .translate:    return "Translating…"
        case .explainError: return "Analyzing error…"
        }
    }

    private func errorMessage(for error: AIActionError) -> String {
        switch error {
        case .licenseRequired:       return "Upgrade to Pro to use AI actions"
        case .networkUnreachable:    return "No network connection"
        case .providerRateLimit:     return "Rate limited — try again shortly"
        case .providerAuthFailed:    return "Check API key in Settings"
        case .clipboardEmpty:        return "Nothing on clipboard"
        case .clipboardAccessDenied: return "Clipboard access denied"
        }
    }
}
```

Note: `resultView` calls `widget.resetToIdle()` and `errorView` also calls `widget.resetToIdle()`. This method doesn't exist yet on `AIActionWidget`. Add it in the next step.

- [ ] **Step 4: Add `resetToIdle()` to `Sources/Widgets/AIAction/AIActionWidget.swift`**

Open the file and add this method inside the class body (after `deactivate()`):

```swift
func resetToIdle() {
    state = .idle
}
```

The full method addition — find `func deactivate()` block and add after its closing brace:

```swift
    func resetToIdle() {
        state = .idle
    }
```

- [ ] **Step 5: Build**

```bash
xcodebuild build -scheme NotchPro -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | tail -5
```
Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 6: Run full test suite**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | \
  grep -E "(Test Suite 'All tests'|passed|FAIL)" | tail -5
```
Expected: `Test Suite 'All tests' passed`

- [ ] **Step 7: Commit**

```bash
git add Sources/NotchUI/Widgets/CalendarWidgetView.swift \
        Sources/NotchUI/Widgets/FileShelfWidgetView.swift \
        Sources/NotchUI/Widgets/AIActionWidgetView.swift \
        Sources/Widgets/AIAction/AIActionWidget.swift
git commit -m "feat: polish CalendarWidget, FileShelf, AIAction views — color dots, real icons, copy button"
```
