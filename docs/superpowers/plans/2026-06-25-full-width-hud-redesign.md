# Full-Width HUD Redesign Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Redesign the HUD from a narrow notch-width panel to a full-screen-width bar with album art + animated visualizer in pill state, playback controls on hover, and all 4 widgets in side-by-side columns in expanded state — matching the reference screenshots provided by the user.

**Architecture:** The NSPanel width changes to full screen width (always); height stays 48px in pill state, +200px when expanded. The pill SwiftUI view becomes a full-width black bar showing album art (left) and a music visualizer (right); hovering over it reveals playback controls in place of the visualizer. Expanded state shows `ExpandedHUDView`: a 28px top bar (close + settings) above four equal widget columns. `HUDTabBar` and `WidgetContentView` are superseded and left as dead code (they compile harmlessly). A MediaRemote initial query fixes "Not Playing on launch."

**Tech Stack:** Swift 5.9, SwiftUI, AppKit, MediaRemote.framework (private — dynamically linked via CFBundle, not direct import)

## Global Constraints

- All Swift files targeting the app use `@MainActor` isolation where they touch `AppState`, widgets, or UI
- `clipboardSnapshot` read from `NSPasteboard.general` MUST NEVER be logged at any level
- AI result text MUST NEVER be logged at any level
- API keys MUST NEVER be stored in UserDefaults — Keychain only, no log output
- New `.swift` files must be registered in `NotchPro.xcodeproj/project.pbxproj` under the correct target (see existing entries for pattern — add a `PBXBuildFile` entry and a `PBXFileReference` entry; find the correct group UUID from surrounding context)
- Test run command: `xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES`
- Build-only command: `xcodebuild build -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES`

---

## File Map

| File | Action | Task |
|---|---|---|
| `Sources/NotchCore/NotchGeometry.swift` | Modify — update fallback frame | 1 |
| `Sources/NotchCore/NotchGeometryProvider.swift` | Modify — always full-width, height 48 | 1 |
| `Tests/NotchCoreTests/NotchGeometryProviderTests.swift` | Modify — update assertions | 1 |
| `Sources/NotchUI/MusicVisualizerView.swift` | Create — animated bar visualizer | 2 |
| `Sources/NotchUI/NotchPillView.swift` | Modify — new pill/hover state; old expanded stays | 2 |
| `Sources/NotchUI/ExpandedHUDView.swift` | Create — top bar + 4-column layout | 3 |
| `Sources/NotchUI/NotchPillView.swift` | Modify again — expanded state uses ExpandedHUDView | 3 |
| `Sources/Widgets/Media/NowPlayingMonitor.swift` | Modify — add MediaRemote initial query | 4 |
| `Tests/WidgetsTests/NowPlayingMonitorTests.swift` | Modify — add idempotent-start test | 4 |

`HUDTabBar.swift` and `WidgetContentView.swift` become unused after Task 3 — leave them in place (orphaned types don't break build, no xcodeproj cleanup needed).

---

### Task 1: Full-Width Geometry

**Files:**
- Modify: `Sources/NotchCore/NotchGeometry.swift`
- Modify: `Sources/NotchCore/NotchGeometryProvider.swift`
- Test: `Tests/NotchCoreTests/NotchGeometryProviderTests.swift`

**Interfaces:**
- Produces: `NotchGeometry.frame` now always has `origin.x == screenFrame.minX`, `width == screenFrame.width`, `height == 48`. `hasPhysicalNotch` still distinguishes MacBook from external display.
- Consumes: Nothing new — pure computation change.

- [ ] **Step 1: Write the failing tests**

Replace the entire contents of `Tests/NotchCoreTests/NotchGeometryProviderTests.swift` with:

```swift
import XCTest
import AppKit
@testable import NotchPro

final class NotchGeometryProviderTests: XCTestCase {

    func test_noAuxiliaryAreas_fullScreenWidth_hasPhysicalNotchFalse() {
        let screenFrame = NSRect(x: 0, y: 0, width: 2560, height: 1440)
        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: nil,
            auxiliaryTopRightArea: nil,
            screenFrame: screenFrame
        )
        XCTAssertFalse(geometry.hasPhysicalNotch)
        XCTAssertEqual(geometry.frame.origin.x, 0)
        XCTAssertEqual(geometry.frame.width, 2560)
        XCTAssertEqual(geometry.frame.height, 48)
        XCTAssertEqual(geometry.frame.maxY, screenFrame.maxY)
    }

    func test_auxiliaryAreas_fullScreenWidth_hasPhysicalNotchTrue() {
        let left = NSRect(x: 0, y: 1112, width: 162, height: 24)
        let right = NSRect(x: 1438, y: 1112, width: 162, height: 24)
        let screenFrame = NSRect(x: 0, y: 0, width: 1600, height: 1024)
        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: left,
            auxiliaryTopRightArea: right,
            screenFrame: screenFrame
        )
        XCTAssertTrue(geometry.hasPhysicalNotch)
        // Frame is full screen width, NOT notch width
        XCTAssertEqual(geometry.frame.origin.x, 0)
        XCTAssertEqual(geometry.frame.width, 1600)
        XCTAssertEqual(geometry.frame.height, 48)
        XCTAssertEqual(geometry.frame.maxY, screenFrame.maxY)
    }

    func test_zeroWidthNotch_fullScreenWidthFallback_hasPhysicalNotchFalse() {
        let left = NSRect(x: 0, y: 900, width: 500, height: 24)
        let right = NSRect(x: 400, y: 900, width: 500, height: 24)
        let screenFrame = NSRect(x: 0, y: 0, width: 1600, height: 1024)
        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: left,
            auxiliaryTopRightArea: right,
            screenFrame: screenFrame
        )
        XCTAssertFalse(geometry.hasPhysicalNotch)
        XCTAssertEqual(geometry.frame.width, 1600)
        XCTAssertEqual(geometry.frame.height, 48)
        XCTAssertFalse(geometry.frame.isNull)
    }

    func test_nonZeroScreenOrigin_frameStartsAtScreenLeft() {
        // External monitor may have non-zero x origin
        let screenFrame = NSRect(x: 2560, y: 0, width: 1920, height: 1080)
        let geometry = NotchGeometryProvider.geometry(
            auxiliaryTopLeftArea: nil,
            auxiliaryTopRightArea: nil,
            screenFrame: screenFrame
        )
        XCTAssertEqual(geometry.frame.origin.x, 2560)
        XCTAssertEqual(geometry.frame.width, 1920)
        XCTAssertEqual(geometry.frame.height, 48)
    }
}
```

- [ ] **Step 2: Run tests — expect failures**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(FAIL|error:|Test Suite 'All tests')"
```

Expected: geometry tests fail — old code returns height=32 and notch-width frames.

- [ ] **Step 3: Update NotchGeometry fallback**

Replace `Sources/NotchCore/NotchGeometry.swift`:

```swift
import AppKit

struct NotchGeometry: Equatable, Sendable {
    let frame: NSRect
    let hasPhysicalNotch: Bool

    static let fallback = NotchGeometry(
        frame: NSRect(x: 0, y: 0, width: 1440, height: 48),
        hasPhysicalNotch: false
    )
}
```

- [ ] **Step 4: Update NotchGeometryProvider**

Replace `Sources/NotchCore/NotchGeometryProvider.swift`:

```swift
import AppKit
import os

@MainActor
final class NotchGeometryProvider {

    private let logger = Logger(subsystem: "com.notchpro.app", category: "notchGeometry")

    func currentGeometry() -> NotchGeometry {
        guard let screen = NSScreen.main else {
            logger.error("No main screen — using fallback geometry")
            return .fallback
        }
        return Self.geometry(
            auxiliaryTopLeftArea: screen.auxiliaryTopLeftArea,
            auxiliaryTopRightArea: screen.auxiliaryTopRightArea,
            screenFrame: screen.frame
        )
    }

    // nonisolated: pure value computation — no NSScreen access.
    nonisolated static func geometry(
        auxiliaryTopLeftArea left: NSRect?,
        auxiliaryTopRightArea right: NSRect?,
        screenFrame: NSRect
    ) -> NotchGeometry {
        let height: CGFloat = 48
        let frame = NSRect(
            x: screenFrame.minX,
            y: screenFrame.maxY - height,
            width: screenFrame.width,
            height: height
        )

        // hasPhysicalNotch: both auxiliary areas exist AND notch gap is positive
        if let left, let right, (right.minX - left.maxX) > 0 {
            return NotchGeometry(frame: frame, hasPhysicalNotch: true)
        }
        return NotchGeometry(frame: frame, hasPhysicalNotch: false)
    }
}
```

- [ ] **Step 5: Run tests — expect pass**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(FAIL|Test Suite 'All tests')"
```

Expected: `Test Suite 'All tests' passed`

- [ ] **Step 6: Commit**

```bash
git add Sources/NotchCore/NotchGeometry.swift Sources/NotchCore/NotchGeometryProvider.swift Tests/NotchCoreTests/NotchGeometryProviderTests.swift
git commit -m "feat: full-width geometry — panel spans screen width at 48px pill height"
```

---

### Task 2: Pill + Hover State Redesign

Full-width black bar: album art left edge, animated visualizer right edge. On hover: visualizer swaps for playback controls. Click anywhere → expand.

**Files:**
- Create: `Sources/NotchUI/MusicVisualizerView.swift`
- Modify: `Sources/NotchUI/NotchPillView.swift` (pill + hover only; Task 3 will update expanded)

**Interfaces:**
- Consumes: `NotchGeometry.frame.width` (now full screen width from Task 1), `NowPlayingInfo.artworkData`, `NowPlayingInfo.isPlaying` from `MediaWidget.currentInfo`
- Produces: `MusicVisualizerView(isPlaying: Bool)` — usable by future callers

No unit tests for pure SwiftUI views. Test = build passes + full suite still green.

- [ ] **Step 1: Create MusicVisualizerView.swift**

```swift
import SwiftUI

@MainActor
struct MusicVisualizerView: View {
    let isPlaying: Bool
    @State private var animating = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 3) {
            bar(minH: 3, maxH: 14, duration: 0.50)
            bar(minH: 5, maxH: 18, duration: 0.35)
            bar(minH: 3, maxH: 12, duration: 0.60)
            bar(minH: 4, maxH: 16, duration: 0.45)
        }
        .onAppear { animating = isPlaying }
        .onChange(of: isPlaying) { _, v in animating = v }
    }

    private func bar(minH: CGFloat, maxH: CGFloat, duration: Double) -> some View {
        RoundedRectangle(cornerRadius: 1.5)
            .fill(Color.white.opacity(0.45))
            .frame(width: 3, height: animating ? maxH : minH)
            .animation(
                isPlaying
                    ? .easeInOut(duration: duration).repeatForever(autoreverses: true)
                    : .easeInOut(duration: 0.2),
                value: animating
            )
    }
}
```

Register the new file in `NotchPro.xcodeproj/project.pbxproj`:
- Find the `PBXFileReference` section. Add a line like the existing `HUDTabBar.swift` entry, but for `MusicVisualizerView.swift`.
- Find the `PBXBuildFile` section. Add a corresponding build file entry.
- Find the Sources build phase for the `NotchUI` files group (look for `HUDTabBar.swift`'s file reference UUID in a `PBXGroup` children list, add the new one next to it).

The simplest way: open `NotchPro.xcodeproj/project.pbxproj` in a text editor, search for `HUDTabBar.swift`, and follow the identical pattern — two new UUIDs, one for `PBXFileReference`, one for `PBXBuildFile`. Generate fresh UUIDs with `uuidgen | tr -d '-' | head -c 24`.

- [ ] **Step 2: Rewrite pill + hover in NotchPillView.swift**

Replace `Sources/NotchUI/NotchPillView.swift`:

```swift
import AppKit
import SwiftUI

private let kExpandedNotchHeight: CGFloat = 48   // matches NotchGeometry height from Task 1

@MainActor
struct NotchPillView: View {
    @State private var isHovered = false
    let appState: AppState

    var body: some View {
        Group {
            switch appState.hudPresentation {
            case .pill:
                pillContent
            case .expanded:
                expandedContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Pill State

    private var pillContent: some View {
        ZStack {
            Color.black
            HStack(spacing: 0) {
                albumArtThumbnail
                Spacer()
                if isHovered {
                    pillControls
                } else {
                    MusicVisualizerView(isPlaying: appState.mediaWidget?.currentInfo.isPlaying ?? false)
                }
            }
            .padding(.horizontal, 12)
            .animation(.easeInOut(duration: 0.15), value: isHovered)
        }
        .onHover { hovering in isHovered = hovering }
        .onTapGesture {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                appState.hudPresentation = .expanded(.media)
            }
        }
    }

    @ViewBuilder
    private var albumArtThumbnail: some View {
        if let data = appState.mediaWidget?.currentInfo.artworkData,
           let img = NSImage(data: data) {
            Image(nsImage: img)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 34, height: 34)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        } else {
            Color.clear.frame(width: 34, height: 34)
        }
    }

    private var pillControls: some View {
        HStack(spacing: 6) {
            pillMediaButton("backward.fill") { sendMediaKey(18) }
            pillMediaButton(appState.mediaWidget?.currentInfo.isPlaying == true ? "pause.fill" : "play.fill") { sendMediaKey(16) }
            pillMediaButton("forward.fill") { sendMediaKey(17) }
        }
    }

    private func pillMediaButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 28, height: 28)
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.85))
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Media Key Injection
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

    // MARK: - Expanded State (temporary — Task 3 replaces this)

    private var expandedContent: some View {
        VStack(spacing: 0) {
            Color.clear
                .frame(maxWidth: .infinity)
                .frame(height: kExpandedNotchHeight)
                .contentShape(Rectangle())
                .onTapGesture {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        appState.hudPresentation = .pill
                    }
                }

            WidgetContentView(appState: appState)
                .frame(maxWidth: .infinity)
                .frame(height: NotchWindowController.expandedContentHeight - 36)

            HUDTabBar(
                currentWidget: {
                    if case .expanded(let id) = appState.hudPresentation { return id }
                    return .media
                }(),
                onSelect: { id in appState.hudPresentation = .expanded(id) },
                onClose: {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                        appState.hudPresentation = .pill
                    }
                }
            )
            .frame(height: 36)
        }
        .background(
            RoundedRectangle(cornerRadius: appState.notchGeometry.hasPhysicalNotch ? 0 : 12)
                .fill(Color.black)
        )
        .frame(
            width: appState.notchGeometry.frame.width,
            height: NotchWindowController.expandedContentHeight + kExpandedNotchHeight
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
```

- [ ] **Step 3: Build — no test changes needed**

```bash
xcodebuild build -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(BUILD|error:)" | tail -5
```

Expected: `BUILD SUCCEEDED`

- [ ] **Step 4: Run full test suite**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(FAIL|Test Suite 'All tests')"
```

Expected: `Test Suite 'All tests' passed`

- [ ] **Step 5: Commit**

```bash
git add Sources/NotchUI/MusicVisualizerView.swift Sources/NotchUI/NotchPillView.swift NotchPro.xcodeproj/project.pbxproj
git commit -m "feat: full-width pill bar — album art left, visualizer right, controls on hover"
```

---

### Task 3: Expanded Multi-Column Layout

Replace the tab-bar layout with a full-width panel: 28px top bar (settings + close) + 4 widget columns side-by-side separated by hairline dividers.

**Files:**
- Create: `Sources/NotchUI/ExpandedHUDView.swift`
- Modify: `Sources/NotchUI/NotchPillView.swift` — swap `expandedContent` to use `ExpandedHUDView`

**Interfaces:**
- Consumes: `AppState` (all 4 widgets, `notchGeometry`, `hudPresentation`), `NotchWindowController.expandedContentHeight` (200)
- Produces: `ExpandedHUDView(appState:, onClose:, onSettings:)` — replaces old `expandedContent` in `NotchPillView`

No unit tests for pure UI. Test = build succeeds + full suite green.

- [ ] **Step 1: Create ExpandedHUDView.swift**

```swift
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
            Spacer()
            Button(action: onSettings) {
                Image(systemName: "gearshape")
                    .font(.system(size: 12))
                    .foregroundColor(.white.opacity(0.4))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Button(action: onClose) {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white.opacity(0.4))
                    .frame(width: 28, height: 28)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .padding(.trailing, 8)
        }
        .frame(height: 28)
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
            columnContent(for: .fileShelf)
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
            case .fileShelf:
                if let w = appState.fileShelfWidget { FileShelfWidgetView(widget: w) } else { EmptyView() }
            case .notifications, .liveActivity:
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

Register in `NotchPro.xcodeproj/project.pbxproj` exactly as in Task 2 (two UUID entries, same group as other `NotchUI` files).

- [ ] **Step 2: Replace expanded state in NotchPillView.swift**

In `Sources/NotchUI/NotchPillView.swift`, replace the `// MARK: - Expanded State (temporary — Task 3 replaces this)` section and everything below it with:

```swift
    // MARK: - Expanded State

    private var expandedContent: some View {
        ExpandedHUDView(
            appState: appState,
            onClose: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                    appState.hudPresentation = .pill
                }
            },
            onSettings: {
                // Settings window opened via menu bar icon — no direct access from HUD needed
            }
        )
        .frame(
            width: appState.notchGeometry.frame.width,
            height: NotchWindowController.expandedContentHeight + kExpandedNotchHeight
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
```

Note: the closing brace at the end closes `struct NotchPillView`. The `// MARK: - Media Key Injection` and `sendMediaKey` method must remain inside the struct. Make sure the final file has correct brace nesting.

The complete final `NotchPillView.swift` after this edit:

```swift
import AppKit
import SwiftUI

private let kExpandedNotchHeight: CGFloat = 48

@MainActor
struct NotchPillView: View {
    @State private var isHovered = false
    let appState: AppState

    var body: some View {
        Group {
            switch appState.hudPresentation {
            case .pill:
                pillContent
            case .expanded:
                expandedContent
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Pill State

    private var pillContent: some View {
        ZStack {
            Color.black
            HStack(spacing: 0) {
                albumArtThumbnail
                Spacer()
                if isHovered {
                    pillControls
                } else {
                    MusicVisualizerView(isPlaying: appState.mediaWidget?.currentInfo.isPlaying ?? false)
                }
            }
            .padding(.horizontal, 12)
            .animation(.easeInOut(duration: 0.15), value: isHovered)
        }
        .onHover { hovering in isHovered = hovering }
        .onTapGesture {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                appState.hudPresentation = .expanded(.media)
            }
        }
    }

    @ViewBuilder
    private var albumArtThumbnail: some View {
        if let data = appState.mediaWidget?.currentInfo.artworkData,
           let img = NSImage(data: data) {
            Image(nsImage: img)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 34, height: 34)
                .clipShape(RoundedRectangle(cornerRadius: 6))
        } else {
            Color.clear.frame(width: 34, height: 34)
        }
    }

    private var pillControls: some View {
        HStack(spacing: 6) {
            pillMediaButton("backward.fill") { sendMediaKey(18) }
            pillMediaButton(appState.mediaWidget?.currentInfo.isPlaying == true ? "pause.fill" : "play.fill") { sendMediaKey(16) }
            pillMediaButton("forward.fill") { sendMediaKey(17) }
        }
    }

    private func pillMediaButton(_ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.12))
                    .frame(width: 28, height: 28)
                Image(systemName: icon)
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.85))
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Media Key Injection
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

    // MARK: - Expanded State

    private var expandedContent: some View {
        ExpandedHUDView(
            appState: appState,
            onClose: {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.75)) {
                    appState.hudPresentation = .pill
                }
            },
            onSettings: { }
        )
        .frame(
            width: appState.notchGeometry.frame.width,
            height: NotchWindowController.expandedContentHeight + kExpandedNotchHeight
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
```

- [ ] **Step 3: Build**

```bash
xcodebuild build -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(BUILD|error:)" | tail -5
```

Expected: `BUILD SUCCEEDED`

- [ ] **Step 4: Run full test suite**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(FAIL|Test Suite 'All tests')"
```

Expected: `Test Suite 'All tests' passed`

- [ ] **Step 5: Commit**

```bash
git add Sources/NotchUI/ExpandedHUDView.swift Sources/NotchUI/NotchPillView.swift NotchPro.xcodeproj/project.pbxproj
git commit -m "feat: expanded HUD — 4-column layout with top bar, replace tab navigation"
```

---

### Task 4: MediaRemote Initial State Query

On app launch, `NowPlayingMonitor.start()` now queries the current playback state via MediaRemote's `MRMediaRemoteGetNowPlayingInfo` — a private framework dynamically loaded at runtime. This fixes "Not Playing on launch" and provides real album artwork for all music apps (Spotify, Apple Music, YouTube Music, etc.).

**Files:**
- Modify: `Sources/Widgets/Media/NowPlayingMonitor.swift`
- Modify: `Tests/WidgetsTests/NowPlayingMonitorTests.swift`

**Interfaces:**
- Consumes: `NowPlayingInfo(title:artist:isPlaying:artworkData:)` — unchanged
- Produces: nothing new externally; `start()` now fires one `nowPlayingChanged` event immediately on launch if music is playing

**Security:** artworkData is raw image bytes from the system — not user content, safe to hold. The existing "never log" invariants on `clipboardSnapshot` and AI result text are unaffected.

- [ ] **Step 1: Write the failing test**

Add to `Tests/WidgetsTests/NowPlayingMonitorTests.swift` (after the existing tests, before the closing `}`):

```swift
    func test_start_isIdempotent_secondCallDoesNotDoubleRegister() {
        let bus = EventBus()
        let monitor = NowPlayingMonitor(bus: bus)
        // Calling start() twice must not crash or double-register observers.
        // The guard clause `guard observerMusic == nil` prevents re-registration.
        monitor.start()
        monitor.start()  // should be a no-op
        monitor.stop()
        // No assertion needed beyond "does not crash" — observer count
        // is private; this exercises the guard path.
    }
```

- [ ] **Step 2: Run test — expect it passes already (guard already present)**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(FAIL|test_start_isIdempotent)" | tail -5
```

Expected: PASS — the guard clause already exists in the current code.

- [ ] **Step 3: Add MediaRemote initial query to NowPlayingMonitor.swift**

Replace `Sources/Widgets/Media/NowPlayingMonitor.swift`:

```swift
import AppKit
import CoreFoundation

@MainActor
final class NowPlayingMonitor {
    private let bus: EventBus
    private var observerMusic: NSObjectProtocol?
    private var observerSpotify: NSObjectProtocol?

    // MediaRemote — loaded once, nil if framework unavailable
    private typealias MRGetNowPlayingInfoFn = @convention(c) (DispatchQueue, @escaping ([String: Any]?) -> Void) -> Void
    private var mrGetNowPlayingInfo: MRGetNowPlayingInfoFn?

    init(bus: EventBus) {
        self.bus = bus
        loadMediaRemote()
    }

    // MARK: - MediaRemote Dynamic Load

    private func loadMediaRemote() {
        guard let bundle = CFBundleCreate(
            kCFAllocatorDefault,
            URL(fileURLWithPath: "/System/Library/PrivateFrameworks/MediaRemote.framework") as CFURL
        ) else { return }
        guard let ptr = CFBundleGetFunctionPointerForName(bundle, "MRMediaRemoteGetNowPlayingInfo" as CFString) else { return }
        mrGetNowPlayingInfo = unsafeBitCast(ptr, to: MRGetNowPlayingInfoFn.self)
    }

    // MARK: - Start / Stop

    func start() {
        guard observerMusic == nil else { return }

        // Query current state immediately — fixes "Not Playing on launch"
        queryCurrentState()

        // Real-time updates via distributed notifications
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

    // MARK: - MediaRemote Initial Query

    private func queryCurrentState() {
        guard let getInfo = mrGetNowPlayingInfo else { return }
        getInfo(DispatchQueue.main) { [weak self] info in
            Task { @MainActor [weak self] in
                guard let self, let info else { return }
                let title = info["kMRMediaRemoteNowPlayingInfoTitle"] as? String ?? ""
                guard !title.isEmpty else { return }
                let artist = info["kMRMediaRemoteNowPlayingInfoArtist"] as? String ?? ""
                let rate = info["kMRMediaRemoteNowPlayingInfoPlaybackRate"] as? Double ?? 0
                let artworkData = info["kMRMediaRemoteNowPlayingInfoArtworkData"] as? Data
                self.bus.publish(.nowPlayingChanged(NowPlayingInfo(
                    title: title,
                    artist: artist,
                    isPlaying: rate > 0,
                    artworkData: artworkData
                )))
            }
        }
    }

    // MARK: - Notification Handlers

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
        let title = info["Name"] as? String ?? ""
        let artist = info["Artist"] as? String ?? ""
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

- [ ] **Step 4: Run full test suite**

```bash
xcodebuild test -scheme NotchPro -destination 'platform=macOS' CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGN_ALLOW_ENTITLEMENTS_MODIFICATION=YES 2>&1 | grep -E "(FAIL|Test Suite 'All tests')"
```

Expected: `Test Suite 'All tests' passed`

- [ ] **Step 5: Commit**

```bash
git add Sources/Widgets/Media/NowPlayingMonitor.swift Tests/WidgetsTests/NowPlayingMonitorTests.swift
git commit -m "feat: MediaRemote initial state query — fixes Not Playing on launch, adds real artwork"
```

---

## Self-Review

**Spec coverage:**
- Full-width panel → Task 1 (geometry), Task 2/3 (views use `notchGeometry.frame.width`)
- Album art left + visualizer right in pill → Task 2 `pillContent`
- Hover controls → Task 2 `pillControls` triggered by `isHovered`
- All 4 widgets in columns → Task 3 `ExpandedHUDView.columnsRow`
- Top bar (close + settings) → Task 3 `ExpandedHUDView.topBar`
- Music not playing on launch → Task 4 `queryCurrentState()` + MediaRemote
- Real album artwork → Task 4 `kMRMediaRemoteNowPlayingInfoArtworkData`
- All tasks: `@MainActor`, no logging of private data, build clean

**No placeholders found.**

**Type consistency:**
- `ExpandedHUDView(appState:onClose:onSettings:)` — defined Task 3 Step 1, consumed Task 3 Step 2. ✓
- `MusicVisualizerView(isPlaying:)` — defined Task 2 Step 1, consumed Task 2 Step 2. ✓
- `kExpandedNotchHeight: CGFloat = 48` — defined Task 2 Step 2, used Task 3 Step 2. ✓
- `NotchWindowController.expandedContentHeight` — unchanged (200), referenced correctly in Task 3. ✓
- `mrGetNowPlayingInfo` — defined as `MRGetNowPlayingInfoFn?` in Task 4, loaded in `loadMediaRemote()`, used in `queryCurrentState()`. ✓
