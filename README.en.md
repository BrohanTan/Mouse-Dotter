# Mouse Dotter

[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-111111?logo=apple&logoColor=white)](#requirements)
[![Swift](https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white)](#build-from-source)
[![License: MIT](https://img.shields.io/badge/license-MIT-2ea44f)](LICENSE)

[简体中文](README.md) | **English**

A native macOS auto clicker and mouse jiggler with fixed points, safe areas, random intervals, pause-on-activity, global stop shortcuts, multi-display selection, and an English/Chinese interface. Everything runs locally, with no account or network connection.

![Mouse Dotter window](screenshot.png)

## Features

### Click mode

- Click repeatedly at a single screen point
- Or draw a **safe area** and click at random points inside it
- Left or right button
- Random wait between `Min` and `Max` seconds for each click
- Stop after a time limit or after a number of clicks

### Wiggle mode

- Moves the pointer along a short, smooth, curved path without clicking
- Draw an activity area, or let the pointer wander around its starting position within the configured random-walk radius
- Same random interval, time/count stopping, and activity pause controls

### Shared controls

- **Pause on activity**: real mouse and keyboard input pauses the session and resumes after a delay
- **Emergency stop**: `Esc` or `Control + Option + Command + S`, also available from the menu-bar menu
- **Multiple displays**: full-screen selection areas on every display and cross-display drag selection
- **Dock + menu-bar presence**: the app appears in the Dock; the menu bar shows the app icon and “Mouse Dotter”, with `●` appended while running
- **Persistent settings**: interval, stop mode, target, and language are remembered
- **Interface language**: switch between `EN` and `中文` from the top-right of the window; takes effect immediately
- Follows the system appearance in light and dark mode

## One-prompt install

Paste this prompt into a terminal-capable AI agent (Claude Code, Codex, Cursor, etc.):

```text
Install Mouse Dotter on this macOS machine:
1. If an old Mouse Dotter is running, ask me to quit it first; do not terminate it yourself.
2. Clone the source: git clone https://github.com/BrohanTan/Mouse-Dotter.git /tmp/Mouse-Dotter
3. In /tmp/Mouse-Dotter, run ./build.sh (if swiftc is missing, install Xcode Command Line Tools first).
4. Copy the generated MouseDotter.app to /Applications and open it.
5. Remind me to manually enable Mouse Dotter under System Settings → Privacy & Security → Accessibility.
6. Do not change any system permission or security settings on my behalf.
```

## Download and use

Prebuilt app: [`dist/MouseDotter-0.2.2-arm64.zip`](dist/MouseDotter-0.2.2-arm64.zip).

1. Unzip `MouseDotter-0.2.2-arm64.zip` and open `MouseDotter.app`.
2. On first launch, grant Accessibility permission:
   - Click **Open System Settings** in the window.
   - Open **System Settings → Privacy & Security → Accessibility**.
   - Enable **Mouse Dotter**, return to the window, and check the permission banner. If it is still orange, press **Re-check**.
3. Choose **Click** or **Wiggle** and configure the target and timing.
4. Press **Start**. The main window hides.
5. To pause, use the “Mouse Dotter ●” menu-bar item or simply use the mouse/keyboard (when pause-on-activity is enabled).
6. To stop, press `Esc` or `⌃⌥⌘S`, use the menu-bar menu, or click **Stop** in the main window.

> For a safe area, draw a rectangle over something harmless. Avoid areas with delete, send, or payment buttons.

## Requirements

- macOS 13 or later
- Apple Silicon (arm64) for the current build and the prebuilt zip
- Accessibility permission (needed to send synthetic clicks and pointer moves)

## Build from source

Requires a Swift 5.9+ toolchain from the Xcode Command Line Tools:

```sh
git clone https://github.com/BrohanTan/Mouse-Dotter.git
cd Mouse-Dotter
./build.sh
open MouseDotter.app
```

`build.sh` compiles `Sources/*.swift`, assembles `MouseDotter.app`, and applies an ad-hoc code signature. The icon is generated with Pillow by `make_icon.py`; the generated `Resources/AppIcon.icns` is committed.

Rebuilding changes the code signature, so macOS may ask you to grant Accessibility permission again.

## Project layout

```text
MouseDotter/
├── Sources/
│   ├── AppState.swift         # session state machine, CGEvent actions, event tap
│   ├── AppSettings.swift      # persisted settings, Codable decoding, screen coordinate conversion
│   ├── AppDelegate.swift      # Dock, menu-bar item, menu, window
│   ├── ContentView.swift      # SwiftUI control panel
│   ├── Localization.swift     # English/Chinese strings and language setting
│   ├── SelectionOverlay.swift # multi-display point and area selector
│   └── main.swift             # AppKit entry point
├── Resources/
│   ├── Info.plist
│   └── AppIcon.icns
├── dist/                      # prebuilt zip
├── build.sh
├── make_icon.py
├── screenshot-zh.png
├── screenshot.png
├── LICENSE
└── README.md
```

## How it works

- Native Swift with no third-party runtime dependencies. The UI is SwiftUI; window, menu-bar and event handling are AppKit.
- Clicks are synthesized as `CGEvent` mouse-down / mouse-up events. Wiggle motion is a series of `CGEvent` mouse-moved events along an eased path.
- Pause-on-activity uses a listen-only `CGEventTap`.
- All coordinates use the CoreGraphics desktop coordinate space (top-left origin). Each `NSScreen` gets its own overlay window, supporting cross-display selection.
- Settings are persisted in `UserDefaults`.

## License

MIT — see [LICENSE](LICENSE).
