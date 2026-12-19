# Mouse Dotter

[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-111111?logo=apple&logoColor=white)](#requirements)
[![Swift](https://img.shields.io/badge/Swift-5.9%2B-F05138?logo=swift&logoColor=white)](#build-from-source)
[![License: MIT](https://img.shields.io/badge/license-MIT-2ea44f)](LICENSE)

[简体中文](README.md) | **English**

A native macOS auto clicker and mouse jiggler, functionally inspired by Green Dotter but independently designed and written. Everything runs locally: no accounts, no telemetry, no licence, and no network requests.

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

- **Pause on activity**: real mouse and keyboard input pauses the session and resumes after a delay; Mouse Dotter filters out its own synthetic events
- **Emergency stop**: `Esc` or `Control + Option + Command + S`, also available from the menu-bar menu
- **Dock + menu-bar presence**: the app appears in the Dock; the menu bar shows the app icon and “Mouse Dotter”, with `●` appended while running
- **Persistent settings**: interval, stop mode, target, and language are remembered
- **Interface language**: switch between `EN` and `中文` from the top-right of the window; takes effect immediately
- Follows the system appearance in light and dark mode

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
│   ├── AppDelegate.swift      # menu-bar item, menu, window
│   ├── ContentView.swift      # SwiftUI control panel
│   ├── Localization.swift     # English/Chinese strings and language setting
│   ├── SelectionOverlay.swift # full-desktop point and area selector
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
- Pause-on-activity uses a listen-only `CGEventTap`. Mouse Dotter's own events are tagged and ignored so the app does not pause itself.
- All coordinates use the CoreGraphics desktop coordinate space (top-left origin). The picker creates one borderless overlay window per `NSScreen`, rather than one union window over the whole desktop: macOS may reposition or constrain a single spanning window and mixed display scales make its mapping unreliable. One drag may cross displays, and the shared selection rectangle is drawn on every affected screen.
- Settings are persisted in `UserDefaults` as JSON. The `language` field was added in 0.2.0; missing fields in older saved settings fall back to defaults and the system language.
- This is an independent implementation. **No Green Dotter source code, assets, text, licensing, or update system is used.**

## Privacy

- No network access, analytics, telemetry, crash reporting, or auto-update.
- Only local settings and the chosen screen target coordinates are stored.
- Accessibility permission is used to send clicks/pointer movement and to observe real input for pause-on-activity.

## Limitations

- macOS only; arm64 only for this build.
- Ad-hoc signed, not Developer ID signed or notarized; intended for local/personal use.
- One mode at a time; a single click per interval.
- The original app's calendar scheduling, macro recording/playback, quotas/trials, purchases, and update system are not included.
- If pause-on-activity does not catch keyboard input on your macOS version, also enable Mouse Dotter under **System Settings → Privacy & Security → Input Monitoring** and relaunch.

## Verification

The implementation has been checked with:

- A release Swift build and `codesign --verify --deep --strict`.
- A separate floating sink window: Mouse Dotter's session clicks were delivered to it.
- A wiggle session that performed 3 actions moved the pointer by about 55 points and stopped by count.
- The pause → auto-resume → `Esc` stop state-machine flow.
- A real event tap that observed pointer/scroll activity and paused a running session.
- English/Chinese switching, UserDefaults round-trip, and migration of older settings.
- On a two-display setup (main + upper secondary), the two overlay windows matched the full 1470×956 and 2048×1152 screens, and cross-display drag selection plus secondary-display point selection returned the expected global coordinates.

## License

MIT — see [LICENSE](LICENSE).

This is not the official Green Dotter project and is not affiliated with its author.
