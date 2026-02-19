# Blink (MVP)

> **Blink** is a native, lightweight (<20MB RAM) macOS app that helps you follow the 20-20-20 rule without annoying interruptions.

![Blink App Icon](https://via.placeholder.com/120?text=Eye+Icon)

## Features

- **Native macOS Vibe:** Built with SwiftUI and AppKit, feels like a part of macOS Tahoe.
- **Zero Distractions:** Lives in your menu bar. No Dock icon (configurable).
- **Smart Pause:** Uses system idle detection to pause the timer when you walk away.
- **Gentle Warnings:** A 5-second popup warns you before the break starts, so you can postpone if you're in "the zone".
- **Beautiful Breaks:** Full-screen glassmorphism overlay forces you to take a break while looking great.
- **Healthy Tips:** Suggests random eye exercises and movements during breaks.

## Installation

### Option A: Build from Source (Recommended)
1. Clone the repo.
2. Open `Blink/Blink.xcodeproj` in Xcode.
3. Press `Cmd+R` to run.

### Option B: Pre-built Binary
*(Coming soon to GitHub Releases)*

**Note on Unsigned App:**
Since this is an open-source project without a paid Apple Developer account, the first time you run the app, you may need to:
1. Right-click the app.
2. Select **Open**.
3. Click **Open** in the warning dialog.

## Configuration

Click the Menu Bar icon → **Settings...** to configure:
- **Work Duration:** 5 to 60 minutes (Default: 20m).
- **Break Duration:** 10 to 60 seconds (Default: 20s).
- **Launch at Login:** Toggle to start automatically.

## Development

### Tech Stack
- **Language:** Swift 6.0
- **Frameworks:** SwiftUI, AppKit, ServiceManagement (for Launch at Login), IOKit (for Idle Detection).
- **Architecture:** MVVM with `TimerManager` as the central state machine.

### Key Files
- `BlinkApp.swift`: Main entry point and Menu Bar definition.
- `TimerManager.swift`: The brain of the operation (Timer logic, State machine).
- `WindowManager.swift`: Handles the floating windows (Popup and Break Overlay).
- `IdleService.swift`: Detects user activity.

## License

MIT License. Free to use and modify.
