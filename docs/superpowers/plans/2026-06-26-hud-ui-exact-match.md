# HUD UI Exact Match Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redesign the HUD to exactly match the three reference screenshots — pill (visualizer), pill-hover (controls), and expanded (5-column layout with polished top bar, progress bar, week strip, timer, and camera widgets).

**Architecture:** Six independent passes. Task 1 extends the `NowPlayingInfo` model with playback position/duration/source app and updates the MediaRemote + notification parsers. Tasks 2–3 add two new widgets (Timer, Camera) with their views and tests. Tasks 4–5 redesign the existing MediaWidget and CalendarWidget views in place. Task 6 wires everything into the expanded layout and rebuilds the top bar to match the reference.

**Tech Stack:** Swift 5.9, SwiftUI, AppKit, AVFoundation (camera permission check), `@Observable`, `DistributedNotificationCenter`, MediaRemote private framework (already dynamically loaded), XCTest

## Global Constraints

- macOS 14.0+, Swift 5.9, `SWIFT_STRICT_CONCURRENCY = complete`
- `clipboardSnapshot` and AI result text MUST NEVER be logged at any level
- API keys MUST NEVER be stored outside Keychain
- All new types touching AppKit/SwiftUI/AppState must be `@MainActor`
- `@Observable` (NOT `ObservableObject`/`@Published`) for all observable classes
- No new third-party dependencies
- xcodegen used — `xcodegen generate` required after adding any new `.swift` file
- Build: `xcodebuild build -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES`
- Test: `xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES`

## File Map

| File | Action | Task |
|---|---|---|
| `Sources/NotchCore/AppEvent.swift` | Modify — add `playbackPosition`, `duration`, `sourceApp` to `NowPlayingInfo` | 1 |
| `Sources/Widgets/Media/NowPlayingMonitor.swift` | Modify — extract elapsed/duration/source from Apple Music notif + MediaRemote | 1 |
| `Tests/WidgetsTests/MediaWidgetTests.swift` | Modify — update constructions; add playback/source tests | 1 |
| `Sources/Widgets/Timer/TimerWidget.swift` | Create — countdown timer, phase/round tracking | 2 |
| `Sources/NotchUI/Widgets/TimerWidgetView.swift` | Create — time display, progress bar, controls | 2 |
| `Tests/WidgetsTests/TimerWidgetTests.swift` | Create — timer model tests | 2 |
| `Sources/Widgets/Camera/CameraWidget.swift` | Create — AVFoundation permission check | 3 |
| `Sources/NotchUI/Widgets/CameraWidgetView.swift` | Create — status display, Open Settings button | 3 |
| `NotchProApp/Info.plist` | Modify — add `NSCameraUsageDescription` | 3 |
| `Sources/NotchUI/Widgets/MediaWidgetView.swift` | Modify — 80px art, orange artist, live progress bar, source badge | 4 |
| `Sources/NotchUI/Widgets/CalendarWidgetView.swift` | Modify — add 5-day week strip with today highlighted | 5 |
| `Sources/WidgetKit/WidgetID.swift` | Modify — add `.timer`, `.camera` | 6 |
| `Sources/NotchCore/AppState.swift` | Modify — add `timerWidget`, `cameraWidget` | 6 |
| `Sources/NotchUI/ExpandedHUDView.swift` | Modify — 5 columns, new top bar (tab icons + CTAs + gear + X) | 6 |
| `NotchProApp/main.swift` | Modify — wire `TimerWidget`, `CameraWidget` | 6 |

---

## Task 1: NowPlayingInfo Model Extension

**Files:**
- Modify: `Sources/NotchCore/AppEvent.swift`
- Modify: `Sources/Widgets/Media/NowPlayingMonitor.swift`
- Modify: `Tests/WidgetsTests/MediaWidgetTests.swift`

**Interfaces:**
- Produces: `NowPlayingInfo(title:artist:isPlaying:artworkData:playbackPosition:duration:sourceApp:)` — all new params have defaults so existing call sites compile unchanged
- Produces: Apple Music notifications now populate `playbackPosition` (`"Elapsed Time"` key), `duration` (`"Total Time"` key), `sourceApp` = `"com.apple.Music"`
- Produces: Spotify notifications populate `sourceApp` = `"com.spotify.client"`; `duration` from `"Duration"` key (ms → s); `playbackPosition` from `"Playback Position"` key (seconds)
- Produces: MediaRemote initial query populates all three from `kMRMediaRemoteNowPlayingInfoElapsedTime`, `kMRMediaRemoteNowPlayingInfoDuration`

- [ ] **Step 1: Write failing tests**

Add these tests at the bottom of `Tests/WidgetsTests/MediaWidgetTests.swift` (before the closing `}`):

```swift
func test_nowPlayingInfo_playbackPositionAndDuration_defaultToZero() {
    let info = NowPlayingInfo(title: "T", artist: "A", isPlaying: true)
    XCTAssertEqual(info.playbackPosition, 0)
    XCTAssertEqual(info.duration, 0)
    XCTAssertNil(info.sourceApp)
}

func test_nowPlayingInfo_withPlaybackData_equality() {
    let a = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, playbackPosition: 30, duration: 180, sourceApp: "com.spotify.client")
    let b = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, playbackPosition: 30, duration: 180, sourceApp: "com.spotify.client")
    XCTAssertEqual(a, b)
}

func test_nowPlayingInfo_differentPlaybackPosition_notEqual() {
    let a = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, playbackPosition: 30, duration: 180)
    let b = NowPlayingInfo(title: "T", artist: "A", isPlaying: true, playbackPosition: 60, duration: 180)
    XCTAssertNotEqual(a, b)
}
```

- [ ] **Step 2: Run tests — expect compile failure**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(error:|FAIL)" | head -5
```

Expected: compile errors for missing `playbackPosition` parameter.

- [ ] **Step 3: Update `NowPlayingInfo` in `Sources/NotchCore/AppEvent.swift`**

Replace the `NowPlayingInfo` struct:

```swift
struct NowPlayingInfo: Sendable, Equatable {
    let title: String
    let artist: String
    let isPlaying: Bool
    let artworkData: Data?
    let playbackPosition: TimeInterval
    let duration: TimeInterval
    let sourceApp: String?

    init(
        title: String,
        artist: String,
        isPlaying: Bool,
        artworkData: Data? = nil,
        playbackPosition: TimeInterval = 0,
        duration: TimeInterval = 0,
        sourceApp: String? = nil
    ) {
        self.title = title
        self.artist = artist
        self.isPlaying = isPlaying
        self.artworkData = artworkData
        self.playbackPosition = playbackPosition
        self.duration = duration
        self.sourceApp = sourceApp
    }

    static let empty = NowPlayingInfo(title: "", artist: "", isPlaying: false)
}
```

- [ ] **Step 4: Update `NowPlayingMonitor.swift`**

Replace the entire file:

```swift
import AppKit
import CoreFoundation

@MainActor
final class NowPlayingMonitor {
    private let bus: EventBus
    private var observerMusic: NSObjectProtocol?
    private var observerSpotify: NSObjectProtocol?

    private typealias MRGetNowPlayingInfoFn = @convention(c) (DispatchQueue, @escaping ([String: Any]?) -> Void) -> Void
    private var mrGetNowPlayingInfo: MRGetNowPlayingInfoFn?

    init(bus: EventBus) {
        self.bus = bus
        loadMediaRemote()
    }

    private func loadMediaRemote() {
        guard let bundle = CFBundleCreate(
            kCFAllocatorDefault,
            URL(fileURLWithPath: "/System/Library/PrivateFrameworks/MediaRemote.framework") as CFURL
        ) else { return }
        guard let ptr = CFBundleGetFunctionPointerForName(bundle, "MRMediaRemoteGetNowPlayingInfo" as CFString) else { return }
        mrGetNowPlayingInfo = unsafeBitCast(ptr, to: MRGetNowPlayingInfoFn.self)
    }

    func start() {
        guard observerMusic == nil else { return }
        queryCurrentState()
        let nc = DistributedNotificationCenter.default()

        observerMusic = nc.addObserver(
            forName: NSNotification.Name("com.apple.Music.playerInfo"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in self?.handleAppleMusicNotification(notification) }
        }

        observerSpotify = nc.addObserver(
            forName: NSNotification.Name("com.spotify.client.PlaybackStateChanged"),
            object: nil,
            queue: .main
        ) { [weak self] notification in
            Task { @MainActor [weak self] in self?.handleSpotifyNotification(notification) }
        }
    }

    func stop() {
        let nc = DistributedNotificationCenter.default()
        if let obs = observerMusic { nc.removeObserver(obs) }
        if let obs = observerSpotify { nc.removeObserver(obs) }
        observerMusic = nil
        observerSpotify = nil
    }

    private func queryCurrentState() {
        guard let getInfo = mrGetNowPlayingInfo else { return }
        getInfo(DispatchQueue.main) { [weak self] info in
            Task { @MainActor [weak self] in
                guard let self, let info else { return }
                let title = info["kMRMediaRemoteNowPlayingInfoTitle"] as? String ?? ""
                guard !title.isEmpty else { return }
                let artist   = info["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? ""
                let rate     = info["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? Double ?? 0
                let artwork  = info["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data
                let position = info["kMRMediaRemoteNowPlayingInfoElapsedTime"] as? TimeInterval ?? 0
                let duration = info["kMRMediaRemoteNowPlayingInfoDuration"] as? TimeInterval ?? 0
                self.bus.publish(.nowPlayingChanged(NowPlayingInfo(
                    title: title, artist: artist, isPlaying: rate > 0,
                    artworkData: artwork, playbackPosition: position, duration: duration
                )))
            }
        }
    }

    private func handleAppleMusicNotification(_ notification: Notification) {
        guard let info = notification.userInfo else { return }
        let title    = info["Name"] as? String ?? ""
        let artist   = info["Artist"] as? String ?? ""
        let state    = info["Player State"] as? String ?? ""
        let artwork  = info["artworkData"] as? Data
        let position = info["Elapsed Time"] as? TimeInterval ?? 0
        let duration = info["Total Time"] as? TimeInterval ?? 0
        bus.publish(.nowPlayingChanged(NowPlayingInfo(
            title: title, artist: artist, isPlaying: state == "Playing",
            artworkData: artwork, playbackPosition: position, duration: duration,
            sourceApp: "com.apple.Music"
        )))
    }

    private func handleSpotifyNotification(_ notification: Notification) {
        guard let info = notification.userInfo else { return }
        let title    = info["Name"] as? String ?? ""
        let artist   = info["Artist"] as? String ?? ""
        let state    = info["Player State"] as? String ?? ""
        // Spotify sends duration in ms, position in seconds
        let durationMs = info["Duration"] as? Double ?? 0
        let position   = info["Playback Position"] as? TimeInterval ?? 0
        bus.publish(.nowPlayingChanged(NowPlayingInfo(
            title: title, artist: artist, isPlaying: state == "Playing",
            artworkData: nil, playbackPosition: position, duration: durationMs / 1000,
            sourceApp: "com.spotify.client"
        )))
    }
}
```

- [ ] **Step 5: Run tests — expect pass**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(FAIL|Test Suite 'All tests')" | tail -3
```

Expected: `Test Suite 'All tests' passed`

- [ ] **Step 6: Commit**

```bash
git add Sources/NotchCore/AppEvent.swift Sources/Widgets/Media/NowPlayingMonitor.swift Tests/WidgetsTests/MediaWidgetTests.swift
git commit -m "feat: add playbackPosition, duration, sourceApp to NowPlayingInfo — parse from Apple Music, Spotify, MediaRemote"
```

---

## Task 2: TimerWidget

**Files:**
- Create: `Sources/Widgets/Timer/TimerWidget.swift`
- Create: `Sources/NotchUI/Widgets/TimerWidgetView.swift`
- Create: `Tests/WidgetsTests/TimerWidgetTests.swift`

**Interfaces:**
- Produces: `TimerWidget` with `formattedTime: String`, `progress: Double`, `phaseLabel: String`, `isRunning: Bool`, `start()`, `pause()`, `stop()`, `skip()`
- Consumed by: `ExpandedHUDView` (Task 6) via `appState.timerWidget`

- [ ] **Step 1: Create `Tests/WidgetsTests/TimerWidgetTests.swift`**

```swift
import XCTest
@testable import NotchPro

@MainActor
final class TimerWidgetTests: XCTestCase {

    func test_initialState_formattedTime_is25Minutes() {
        let widget = TimerWidget()
        XCTAssertEqual(widget.formattedTime, "25:00")
    }

    func test_initialState_isNotRunning() {
        let widget = TimerWidget()
        XCTAssertFalse(widget.isRunning)
    }

    func test_initialState_progress_isZero() {
        let widget = TimerWidget()
        XCTAssertEqual(widget.progress, 0.0, accuracy: 0.001)
    }

    func test_phaseLabel_initialIsFocus() {
        let widget = TimerWidget()
        XCTAssertTrue(widget.phaseLabel.contains("Focus"))
    }

    func test_stop_resetsTime() {
        let widget = TimerWidget()
        widget.start()
        widget.stop()
        XCTAssertFalse(widget.isRunning)
        XCTAssertEqual(widget.formattedTime, "25:00")
    }

    func test_skip_switchesPhaseToRest() {
        let widget = TimerWidget()
        widget.skip()
        XCTAssertTrue(widget.phaseLabel.contains("Rest"))
    }

    func test_skip_twice_switchesBackToFocus() {
        let widget = TimerWidget()
        widget.skip()  // → Rest
        widget.skip()  // → Focus
        XCTAssertTrue(widget.phaseLabel.contains("Focus"))
    }

    func test_widgetID_isTimer() {
        let widget = TimerWidget()
        XCTAssertEqual(widget.id, .timer)
    }
}
```

- [ ] **Step 2: Run tests — expect compile failure**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep "error:" | head -3
```

Expected: `error: cannot find type 'TimerWidget'` and `error: type 'WidgetID' has no member 'timer'`

- [ ] **Step 3: Add `.timer` and `.camera` to `WidgetID`**

Replace `Sources/WidgetKit/WidgetID.swift`:

```swift
enum WidgetID: String, Sendable, Equatable, Hashable, CaseIterable {
    case media
    case calendar
    case fileShelf
    case aiAction
    case timer
    case camera
    // v2 stubs — not registered in MVP
    case notifications
    case liveActivity
}
```

- [ ] **Step 4: Create `Sources/Widgets/Timer/TimerWidget.swift`**

```swift
import Observation

enum TimerWidgetPhase: Equatable, Sendable {
    case focus
    case rest
}

@Observable
@MainActor
final class TimerWidget: Widget {
    let id: WidgetID = .timer
    let preferredOrder: Int = 4
    let supportsExpandedPresentation: Bool = true

    private(set) var remainingSeconds: Int = 25 * 60
    private(set) var totalSeconds: Int = 25 * 60
    private(set) var isRunning: Bool = false
    private(set) var phase: TimerWidgetPhase = .focus
    private(set) var round: Int = 1

    private var timerTask: Task<Void, Never>?

    func activate() {}

    func deactivate() { stop() }

    func start() {
        guard !isRunning else { return }
        isRunning = true
        timerTask = Task { @MainActor [weak self] in
            while true {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                guard let self, self.isRunning else { return }
                if self.remainingSeconds > 0 {
                    self.remainingSeconds -= 1
                } else {
                    self.isRunning = false
                    return
                }
            }
        }
    }

    func pause() {
        isRunning = false
        timerTask?.cancel()
        timerTask = nil
    }

    func stop() {
        isRunning = false
        timerTask?.cancel()
        timerTask = nil
        remainingSeconds = totalSeconds
    }

    func skip() {
        stop()
        switch phase {
        case .focus:
            phase = .rest
            totalSeconds = 5 * 60
            remainingSeconds = 5 * 60
        case .rest:
            phase = .focus
            totalSeconds = 25 * 60
            remainingSeconds = 25 * 60
            round += 1
        }
    }

    var formattedTime: String {
        let m = remainingSeconds / 60
        let s = remainingSeconds % 60
        return String(format: "%02d:%02d", m, s)
    }

    var progress: Double {
        guard totalSeconds > 0 else { return 0 }
        return Double(totalSeconds - remainingSeconds) / Double(totalSeconds)
    }

    var phaseLabel: String {
        switch phase {
        case .focus: return "Focus (\(round)/1)"
        case .rest:  return "Rest (\(round)/1)"
        }
    }
}
```

- [ ] **Step 5: Run tests — expect pass**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(FAIL|Test Suite 'All tests')" | tail -3
```

Expected: `Test Suite 'All tests' passed`

- [ ] **Step 6: Create `Sources/NotchUI/Widgets/TimerWidgetView.swift`**

```swift
import SwiftUI

@MainActor
struct TimerWidgetView: View {
    let widget: TimerWidget

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Phase label
            HStack(spacing: 4) {
                Text("🌱")
                    .font(.system(size: 10))
                Text(widget.phaseLabel)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.65))
                Spacer()
            }
            .padding(.bottom, 4)

            // Time display
            Text(widget.formattedTime)
                .font(.system(size: 26, weight: .bold, design: .monospaced))
                .foregroundColor(.white)

            // Progress bar
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Rectangle()
                        .fill(Color.white.opacity(0.08))
                        .frame(height: 2)
                    Rectangle()
                        .fill(Color.green)
                        .frame(width: geo.size.width * widget.progress, height: 2)
                }
            }
            .frame(height: 2)
            .padding(.vertical, 8)

            Spacer(minLength: 0)

            // Controls
            HStack(spacing: 16) {
                timerButton("arrow.counterclockwise") { widget.stop() }
                timerButton(widget.isRunning ? "pause.fill" : "play.fill") {
                    if widget.isRunning { widget.pause() } else { widget.start() }
                }
                timerButton("forward.end.fill") { widget.skip() }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private func timerButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.7))
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
```

- [ ] **Step 7: Run xcodegen**

```bash
cd /Users/captainrogers69/Downloads/notch_pro && xcodegen generate
```

Expected: `✔ Generated: NotchPro.xcodeproj`

- [ ] **Step 8: Build**

```bash
xcodebuild build -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | tail -3
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 9: Commit**

```bash
git add Sources/Widgets/Timer/TimerWidget.swift Sources/NotchUI/Widgets/TimerWidgetView.swift Tests/WidgetsTests/TimerWidgetTests.swift Sources/WidgetKit/WidgetID.swift NotchPro.xcodeproj/project.pbxproj
git commit -m "feat: add TimerWidget with focus/rest phases, formatted time, progress, skip — add .timer/.camera to WidgetID"
```

---

## Task 3: CameraWidget

**Files:**
- Create: `Sources/Widgets/Camera/CameraWidget.swift`
- Create: `Sources/NotchUI/Widgets/CameraWidgetView.swift`
- Modify: `NotchProApp/Info.plist`

**Interfaces:**
- Produces: `CameraWidget` with `accessStatus: CameraAccessStatus`, `openCameraSettings()`
- Consumed by: `ExpandedHUDView` (Task 6) via `appState.cameraWidget`

- [ ] **Step 1: Add `NSCameraUsageDescription` to `NotchProApp/Info.plist`**

Add inside the `<dict>` (after `NSCalendarsUsageDescription`):

```xml
    <key>NSCameraUsageDescription</key>
    <string>Notch Pro shows camera status in the HUD.</string>
```

- [ ] **Step 2: Create `Sources/Widgets/Camera/CameraWidget.swift`**

```swift
import AppKit
import AVFoundation
import Observation

enum CameraAccessStatus: Equatable, Sendable {
    case unknown
    case authorized
    case denied
}

@Observable
@MainActor
final class CameraWidget: Widget {
    let id: WidgetID = .camera
    let preferredOrder: Int = 5
    let supportsExpandedPresentation: Bool = true

    private(set) var accessStatus: CameraAccessStatus = .unknown

    func activate() {
        refreshStatus()
    }

    func deactivate() {}

    func refreshStatus() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:             accessStatus = .authorized
        case .denied, .restricted:   accessStatus = .denied
        case .notDetermined:          accessStatus = .unknown
        @unknown default:             accessStatus = .unknown
        }
    }

    func openCameraSettings() {
        guard let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Camera") else { return }
        NSWorkspace.shared.open(url)
    }
}
```

- [ ] **Step 3: Create `Sources/NotchUI/Widgets/CameraWidgetView.swift`**

```swift
import SwiftUI

@MainActor
struct CameraWidgetView: View {
    let widget: CameraWidget

    var body: some View {
        VStack(spacing: 8) {
            Spacer(minLength: 0)

            // Camera icon with optional denial badge
            ZStack(alignment: .bottomTrailing) {
                Circle()
                    .fill(Color.white.opacity(0.06))
                    .frame(width: 44, height: 44)
                Image(systemName: "camera.fill")
                    .font(.system(size: 18))
                    .foregroundColor(.white.opacity(0.45))
                if widget.accessStatus == .denied {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.red.opacity(0.85))
                        .background(Circle().fill(Color.black).frame(width: 12, height: 12))
                }
            }

            switch widget.accessStatus {
            case .authorized:
                Text("Camera Active")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.5))
            case .denied:
                Text("Camera Access Denied")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.5))
                    .multilineTextAlignment(.center)
                Button("Open Settings") {
                    widget.openCameraSettings()
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.white.opacity(0.12))
                )
                .buttonStyle(.plain)
            case .unknown:
                Text("Camera unavailable")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.3))
            }

            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
```

- [ ] **Step 4: Run xcodegen**

```bash
cd /Users/captainrogers69/Downloads/notch_pro && xcodegen generate
```

Expected: `✔ Generated: NotchPro.xcodeproj`

- [ ] **Step 5: Build**

```bash
xcodebuild build -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | tail -3
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 6: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(FAIL|Test Suite 'All tests')" | tail -3
```

Expected: `Test Suite 'All tests' passed`

- [ ] **Step 7: Commit**

```bash
git add Sources/Widgets/Camera/CameraWidget.swift Sources/NotchUI/Widgets/CameraWidgetView.swift NotchProApp/Info.plist NotchPro.xcodeproj/project.pbxproj
git commit -m "feat: add CameraWidget with permission status check and Open Settings action"
```

---

## Task 4: MediaWidgetView Redesign

**Files:**
- Modify: `Sources/NotchUI/Widgets/MediaWidgetView.swift`

**Interfaces:**
- Consumes: `NowPlayingInfo.playbackPosition`, `NowPlayingInfo.duration`, `NowPlayingInfo.sourceApp` (from Task 1)
- Produces: redesigned view — 80px album art, orange artist, live progress bar, source app badge on artwork corner

No unit tests for pure SwiftUI views. Test = build + visual verification.

- [ ] **Step 1: Replace `Sources/NotchUI/Widgets/MediaWidgetView.swift`**

```swift
import AppKit
import SwiftUI

@MainActor
struct MediaWidgetView: View {
    let widget: MediaWidget
    // Local position offset for live scrubbing while playing
    @State private var lastInfo: NowPlayingInfo = .empty
    @State private var localPosition: TimeInterval = 0

    var body: some View {
        HStack(spacing: 10) {
            artworkView
            trackInfoAndControls
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .onChange(of: widget.currentInfo) { _, info in
            lastInfo = info
            localPosition = info.playbackPosition
        }
        .onAppear {
            lastInfo = widget.currentInfo
            localPosition = widget.currentInfo.playbackPosition
        }
        // Increment local position every second while playing
        .onReceive(
            Timer.publish(every: 1, on: .main, in: .common).autoconnect()
        ) { _ in
            guard widget.currentInfo.isPlaying,
                  widget.currentInfo.duration > 0,
                  localPosition < widget.currentInfo.duration
            else { return }
            localPosition += 1
        }
    }

    // MARK: - Artwork

    @ViewBuilder
    private var artworkView: some View {
        ZStack(alignment: .bottomTrailing) {
            Group {
                if let data = widget.currentInfo.artworkData,
                   let nsImage = NSImage(data: data) {
                    Image(nsImage: nsImage)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                } else {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.white.opacity(0.07))
                        .overlay(
                            Image(systemName: "music.note")
                                .font(.system(size: 28))
                                .foregroundColor(.white.opacity(0.2))
                        )
                }
            }
            .frame(width: 80, height: 80)
            .clipShape(RoundedRectangle(cornerRadius: 10))

            // Source app badge (bottom-right corner of artwork)
            if let sourceApp = widget.currentInfo.sourceApp,
               let appIcon = runningAppIcon(bundleID: sourceApp) {
                Image(nsImage: appIcon)
                    .resizable()
                    .frame(width: 18, height: 18)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .offset(x: 4, y: 4)
            }
        }
    }

    // MARK: - Track Info + Controls

    private var trackInfoAndControls: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(widget.currentInfo.title.isEmpty ? "Not Playing" : widget.currentInfo.title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.white)
                .lineLimit(1)

            Text(widget.currentInfo.artist.isEmpty ? " " : widget.currentInfo.artist)
                .font(.system(size: 11))
                .foregroundColor(Color(red: 0.85, green: 0.55, blue: 0.35))  // warm orange
                .lineLimit(1)

            progressBar
                .padding(.top, 2)

            timeLabels

            Spacer(minLength: 0)

            controlsRow
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Progress Bar

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Rectangle()
                    .fill(Color.white.opacity(0.12))
                    .frame(height: 2)
                Rectangle()
                    .fill(Color.white.opacity(0.75))
                    .frame(
                        width: progressFraction * geo.size.width,
                        height: 2
                    )
            }
        }
        .frame(height: 2)
    }

    private var timeLabels: some View {
        HStack {
            Text(formatTime(localPosition))
                .font(.system(size: 9, design: .monospaced))
                .foregroundColor(.white.opacity(0.4))
            Spacer()
            Text(formatTime(widget.currentInfo.duration))
                .font(.system(size: 9, design: .monospaced))
                .foregroundColor(.white.opacity(0.4))
        }
    }

    // MARK: - Controls

    private var controlsRow: some View {
        HStack(spacing: 16) {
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

    // MARK: - Helpers

    private var progressFraction: Double {
        let dur = widget.currentInfo.duration
        guard dur > 0 else { return 0 }
        return min(localPosition / dur, 1.0)
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    private func runningAppIcon(bundleID: String) -> NSImage? {
        NSWorkspace.shared.runningApplications
            .first { $0.bundleIdentifier == bundleID }?
            .icon
    }

    // MARK: - Media Keys
    // NX_KEYTYPE_PLAY=16, NX_KEYTYPE_NEXT=17, NX_KEYTYPE_PREVIOUS=18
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

- [ ] **Step 2: Build**

```bash
xcodebuild build -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | tail -3
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(FAIL|Test Suite 'All tests')" | tail -3
```

Expected: `Test Suite 'All tests' passed`

- [ ] **Step 4: Commit**

```bash
git add Sources/NotchUI/Widgets/MediaWidgetView.swift
git commit -m "feat: redesign MediaWidgetView — 80px art, orange artist, live progress bar, source app badge"
```

---

## Task 5: CalendarWidgetView Week Strip

**Files:**
- Modify: `Sources/NotchUI/Widgets/CalendarWidgetView.swift`

**Interfaces:**
- Consumes: `CalendarWidget.upcomingEvents`, `CalendarWidget.batteryLevel` — unchanged
- Produces: week strip showing 5 days centered on today (today−2 … today+2), today highlighted with white circle

No model changes needed. No new test file.

- [ ] **Step 1: Replace `Sources/NotchUI/Widgets/CalendarWidgetView.swift`**

```swift
import SwiftUI

@MainActor
struct CalendarWidgetView: View {
    let widget: CalendarWidget
    private let cal = Calendar.current

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            monthHeader
            weekStrip
                .padding(.vertical, 6)
            Divider().background(Color.white.opacity(0.08))
            content
                .padding(.top, 6)
            Spacer(minLength: 0)
            if let level = widget.batteryLevel {
                batteryRow(level: level)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Month Header

    private var monthHeader: some View {
        Text(Date(), format: .dateTime.month(.abbreviated))
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(.white)
    }

    // MARK: - Week Strip

    private var weekStrip: some View {
        let today = Date()
        let days: [Date] = (-2...2).compactMap { cal.date(byAdding: .day, value: $0, to: today) }

        return HStack(spacing: 4) {
            ForEach(days, id: \.self) { date in
                dayCell(date: date, isToday: cal.isDateInToday(date))
            }
        }
    }

    private func dayCell(date: Date, isToday: Bool) -> some View {
        VStack(spacing: 2) {
            Text(date, format: .dateTime.weekday(.abbreviated))
                .font(.system(size: 8))
                .foregroundColor(isToday ? .white : .white.opacity(0.35))
            ZStack {
                if isToday {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 20, height: 20)
                }
                Text(date, format: .dateTime.day())
                    .font(.system(size: 10, weight: isToday ? .bold : .regular))
                    .foregroundColor(isToday ? .black : .white.opacity(0.6))
            }
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Events Content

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
                Text("No Events")
                    .font(.system(size: 10))
                    .foregroundColor(.white.opacity(0.35))
            } else {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(widget.upcomingEvents, id: \.startDate) { event in
                        eventRow(event)
                    }
                }
            }
        }
    }

    private func eventRow(_ event: CalendarEvent) -> some View {
        HStack(spacing: 7) {
            Circle()
                .fill(Color.blue)
                .frame(width: 5, height: 5)
            Text(event.title)
                .font(.system(size: 10))
                .foregroundColor(.white)
                .lineLimit(1)
            Spacer()
            Text(relativeTime(for: event.startDate))
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.4))
        }
    }

    // MARK: - Battery

    private func batteryRow(level: Int) -> some View {
        HStack(spacing: 5) {
            Image(systemName: batteryIcon(for: level))
                .font(.system(size: 10))
                .foregroundColor(level <= 20 ? .red : .white.opacity(0.35))
            Text("\(level)%")
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.35))
            Spacer()
        }
        .padding(.top, 4)
    }

    // MARK: - Helpers

    private func relativeTime(for date: Date) -> String {
        let s = date.timeIntervalSinceNow
        guard s > 0 else { return date.formatted(.dateTime.hour().minute()) }
        let m = Int(s / 60)
        return m < 60 ? "in \(m)m" : "in \(m / 60)h"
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

- [ ] **Step 2: Build**

```bash
xcodebuild build -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | tail -3
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 3: Run tests**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(FAIL|Test Suite 'All tests')" | tail -3
```

Expected: `Test Suite 'All tests' passed`

- [ ] **Step 4: Commit**

```bash
git add Sources/NotchUI/Widgets/CalendarWidgetView.swift
git commit -m "feat: add week strip to CalendarWidget — 5-day centered strip, today highlighted"
```

---

## Task 6: Expanded HUD Wiring + Top Bar Redesign

Wire `TimerWidget` and `CameraWidget` into the app, add them to `AppState`, and rebuild `ExpandedHUDView` with 5 columns and the new top bar (tab icons + CTAs + gear + X).

**Files:**
- Modify: `Sources/NotchCore/AppState.swift`
- Modify: `Sources/NotchUI/ExpandedHUDView.swift`
- Modify: `NotchProApp/main.swift`

**Interfaces:**
- Consumes: `TimerWidget` (Task 2), `CameraWidget` (Task 3), `WidgetID.timer/.camera` (Task 2)
- Produces: `ExpandedHUDView` with 5 columns (media/calendar/aiAction/timer/camera) and new top bar

- [ ] **Step 1: Add `timerWidget` and `cameraWidget` to `Sources/NotchCore/AppState.swift`**

Replace the entire file:

```swift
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

    var mediaWidget: MediaWidget?
    var calendarWidget: CalendarWidget?
    var fileShelfWidget: FileShelfWidget?
    var aiActionWidget: AIActionWidget?
    var timerWidget: TimerWidget?
    var cameraWidget: CameraWidget?

    func update(geometry: NotchGeometry) {
        notchGeometry = geometry
    }

    func update(licenseState: LicenseState) {
        self.licenseState = licenseState
    }
}
```

- [ ] **Step 2: Wire `TimerWidget` and `CameraWidget` in `NotchProApp/main.swift`**

Replace the entire file:

```swift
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
```

- [ ] **Step 3: Replace `Sources/NotchUI/ExpandedHUDView.swift`**

```swift
import AppKit
import SwiftUI

@MainActor
struct ExpandedHUDView: View {
    let appState: AppState
    let onClose: () -> Void
    let onSettings: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Rectangle()
                .fill(Color.white.opacity(0.08))
                .frame(height: 1)
            columnsRow
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black)
        .clipShape(
            RoundedRectangle(
                cornerRadius: appState.notchGeometry.hasPhysicalNotch ? 0 : 12
            )
        )
    }

    // MARK: - Top Bar

    private var topBar: some View {
        HStack(spacing: 0) {
            // Left: widget category tab icons
            tabIconsGroup
            Spacer()
            // Right: CTA buttons + gear + close
            ctaButtons
            topBarButton("gearshape", action: onSettings)
            topBarButton("xmark", weight: .semibold, action: onClose)
                .padding(.trailing, 6)
        }
        .frame(height: 28)
        .padding(.leading, 8)
    }

    private var tabIconsGroup: some View {
        HStack(spacing: 0) {
            tabIcon("house.fill")
            tabIcon("headphones")
            tabIcon("gamecontroller.fill")
            tabIcon("doc.on.clipboard.fill")
        }
    }

    private func tabIcon(_ icon: String) -> some View {
        Image(systemName: icon)
            .font(.system(size: 11))
            .foregroundColor(.white.opacity(0.45))
            .frame(width: 28, height: 28)
            .contentShape(Rectangle())
    }

    private var ctaButtons: some View {
        HStack(spacing: 6) {
            ctaButton(
                title: "Rate App ❤️",
                gradient: [Color(red: 0.65, green: 0.35, blue: 0.9), Color(red: 0.8, green: 0.3, blue: 0.7)]
            ) {
                // Replace with your review URL when live on the App Store
                if let url = URL(string: "https://notchpro.app") {
                    NSWorkspace.shared.open(url)
                }
            }
            ctaButton(
                title: "Explore Premium",
                gradient: [Color(red: 0.95, green: 0.45, blue: 0.55), Color(red: 0.9, green: 0.35, blue: 0.75)]
            ) {
                onSettings()
            }
        }
        .padding(.trailing, 8)
    }

    private func ctaButton(title: String, gradient: [Color], action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    LinearGradient(
                        colors: gradient,
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .clipShape(Capsule())
                )
        }
        .buttonStyle(.plain)
    }

    private func topBarButton(_ icon: String, weight: Font.Weight = .regular, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: weight))
                .foregroundColor(.white.opacity(0.4))
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Columns

    private var columnsRow: some View {
        HStack(spacing: 0) {
            columnContent(for: .media)
            columnDivider
            columnContent(for: .calendar)
            columnDivider
            columnContent(for: .aiAction)
            columnDivider
            columnContent(for: .timer)
            columnDivider
            columnContent(for: .camera)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder
    private func columnContent(for id: WidgetID) -> some View {
        Group {
            switch id {
            case .media:
                if let w = appState.mediaWidget { MediaWidgetView(widget: w) } else { EmptyView() }
            case .calendar:
                if let w = appState.calendarWidget { CalendarWidgetView(widget: w) } else { EmptyView() }
            case .aiAction:
                if let w = appState.aiActionWidget { AIActionWidgetView(widget: w) } else { EmptyView() }
            case .timer:
                if let w = appState.timerWidget { TimerWidgetView(widget: w) } else { EmptyView() }
            case .camera:
                if let w = appState.cameraWidget { CameraWidgetView(widget: w) } else { EmptyView() }
            case .fileShelf, .notifications, .liveActivity:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var columnDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.08))
            .frame(width: 1)
            .padding(.vertical, 10)
    }
}
```

- [ ] **Step 4: Build**

```bash
xcodebuild build -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | tail -3
```

Expected: `** BUILD SUCCEEDED **`

- [ ] **Step 5: Run full test suite**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(FAIL|Test Suite 'All tests')" | tail -3
```

Expected: `Test Suite 'All tests' passed`

- [ ] **Step 6: Commit**

```bash
git add Sources/NotchCore/AppState.swift Sources/NotchUI/ExpandedHUDView.swift NotchProApp/main.swift
git commit -m "feat: expanded HUD exact match — 5 columns (media/calendar/AI/timer/camera), tab icons, Rate App + Explore Premium CTAs"
```

---

## Self-Review

**Spec coverage:**
- Pill normal (Image 2) — visualizer right: unchanged, already implemented ✓
- Pill hover (Image 1) — controls right: unchanged, already implemented ✓
- Expanded (Image 3):
  - 5-column layout: Task 6 `columnsRow` (media/calendar/aiAction/timer/camera) ✓
  - Top bar tab icons: Task 6 `tabIconsGroup` ✓
  - "Rate App" + "Explore Premium" CTAs: Task 6 `ctaButtons` ✓
  - Gear + X: Task 6 `topBarButton` ✓
  - Album art 80px: Task 4 ✓
  - Orange artist: Task 4 ✓
  - Progress bar + time labels: Task 4 (`progressBar`, `timeLabels`, live via Timer.publish) ✓
  - Source app badge: Task 4 `runningAppIcon(bundleID:)` ✓
  - Calendar week strip: Task 5 `weekStrip` ✓
  - Timer widget: Task 2 ✓
  - Camera widget: Task 3 ✓

**Placeholder scan:** None found. All code blocks complete.

**Type consistency:**
- `TimerWidget.formattedTime`, `.progress`, `.phaseLabel`, `.isRunning`, `.start()/.pause()/.stop()/.skip()` — defined Task 2 Step 4, used Task 2 Step 6 (`TimerWidgetView`) ✓
- `CameraWidget.accessStatus`, `.openCameraSettings()`, `.refreshStatus()` — defined Task 3 Step 2, used Task 3 Step 3 ✓
- `NowPlayingInfo.playbackPosition`, `.duration`, `.sourceApp` — defined Task 1 Step 3, used Task 4 Step 1 ✓
- `appState.timerWidget`, `appState.cameraWidget` — added Task 6 Step 1, wired Task 6 Step 2, consumed Task 6 Step 3 ✓
- `WidgetID.timer`, `.camera` — added Task 2 Step 3, referenced Task 6 Step 3 ✓
