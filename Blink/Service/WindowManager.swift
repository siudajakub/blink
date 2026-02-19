import Cocoa
import SwiftUI
import UserNotifications

// Custom window subclass to ensure the borderless window can receive input safely
class OverlayWindow: NSWindow {
    override var canBecomeKey: Bool { return true }
    override var canBecomeMain: Bool { return true }
}

class WindowManager: WindowManaging {
    static let shared = WindowManager()
    
    private var warningPanel: NSPanel?
    private var breakWindows: [NSWindow] = []
    private var isDismissing = false
    
    // Single shared event monitor to avoid leaks on multi-monitor
    private var breakKeyMonitor: Any?
    
    private init() {
        // Request notification permissions on init
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }
    
    // MARK: - Warning Panel
    
    func showWarningPanel(secondsRemaining: Int, onPostpone: @escaping () -> Void) {
        // Always recreate to get a fresh closure and countdown
        hideWarningPanel()
        createWarningPanel(secondsRemaining: secondsRemaining, onPostpone: onPostpone)
        warningPanel?.makeKeyAndOrderFront(nil)
    }
    
    func updateWarningCountdown(_ seconds: Int) {
        // No-op: WarningView manages its own countdown timer internally
        // to avoid SwiftUI "entangle context after pre-commit" errors
    }
    
    func hideWarningPanel() {
        warningPanel?.orderOut(nil)
        warningPanel = nil
    }
    
    // MARK: - Notification-based Warning
    
    func showNotificationWarning(onPostpone: @escaping () -> Void) {
        let content = UNMutableNotificationContent()
        content.title = "Break Coming Up"
        content.body = "A 20-20-20 break starts in 5 seconds. Click to postpone."
        content.sound = .default
        content.categoryIdentifier = "BREAK_WARNING"
        
        let request = UNNotificationRequest(identifier: "breakWarning", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }
    
    // MARK: - Break Overlay
    
    func showBreakOverlay(duration: TimeInterval, onEndBreak: @escaping () -> Void) {
        // Reset state
        isDismissing = false
        
        // Ensure old windows are completely gone before starting
        for window in breakWindows {
            window.close()
        }
        breakWindows.removeAll()
        removeBreakKeyMonitor()
        
        // Determine the primary screen
        let allScreens = NSScreen.screens
        guard !allScreens.isEmpty else { return }
        let primaryScreen = NSScreen.main ?? allScreens.first!
        
        // Install a single shared keyboard monitor for all break windows
        installBreakKeyMonitor(onEndBreak: onEndBreak)
        
        // Create fresh windows for every screen
        for screen in allScreens {
            let window = createBreakWindow(for: screen, duration: duration, onEndBreak: onEndBreak)
            window.alphaValue = 0.0
            breakWindows.append(window)
            
            if screen == primaryScreen {
                window.makeKeyAndOrderFront(nil)
            } else {
                window.orderFront(nil)
            }
            
            // Subtle fade-in
            window.animator().alphaValue = 1.0
        }
    }
    
    func hideBreakOverlay() {
        guard !isDismissing else { return }
        isDismissing = true
        
        let windowsToClose = breakWindows
        breakWindows.removeAll()
        removeBreakKeyMonitor()
        
        for (index, window) in windowsToClose.enumerated() {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(index) * 10_000_000)
                window.alphaValue = 0.0
                window.orderOut(nil)
                window.close()
            }
        }
    }
    
    // MARK: - Break Key Monitor (Single, Shared)
    
    private func installBreakKeyMonitor(onEndBreak: @escaping () -> Void) {
        breakKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53 { // Escape
                onEndBreak()
                return nil
            } else if event.modifierFlags.contains(.command) && event.charactersIgnoringModifiers == "q" {
                self?.hideBreakOverlay()
                NSApp.terminate(nil)
                return nil
            }
            return event
        }
    }
    
    private func removeBreakKeyMonitor() {
        if let monitor = breakKeyMonitor {
            NSEvent.removeMonitor(monitor)
            breakKeyMonitor = nil
        }
    }
    
    // MARK: - Window Creation
    
    private func createWarningPanel(secondsRemaining: Int, onPostpone: @escaping () -> Void) {
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 100),
            styleMask: [.nonactivatingPanel, .titled, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        
        panel.level = .floating
        panel.isFloatingPanel = true
        panel.titlebarAppearsTransparent = true
        panel.title = ""
        panel.isMovableByWindowBackground = true
        
        // Position based on user preference
        let position = UserDefaults.standard.string(forKey: UserDefaultsKeys.warningPosition) ?? "Top Right"
        
        if let screen = NSScreen.main {
            let screenRect = screen.visibleFrame
            var x: CGFloat = screenRect.maxX - 320
            var y: CGFloat = screenRect.maxY - 120
            
            switch position {
            case "Top Left":
                x = screenRect.minX + 20
                y = screenRect.maxY - 120
            case "Bottom Right":
                x = screenRect.maxX - 320
                y = screenRect.minY + 20
            case "Bottom Left":
                x = screenRect.minX + 20
                y = screenRect.minY + 20
            case "Center":
                x = screenRect.midX - 150
                y = screenRect.midY - 50
            default: // Top Right
                x = screenRect.maxX - 320
                y = screenRect.maxY - 120
            }
            
            panel.setFrameOrigin(NSPoint(x: x, y: y))
        }
        
        let hostingView = NSHostingView(rootView: WarningView(
            secondsRemaining: secondsRemaining,
            onPostpone: onPostpone
        ))
        panel.contentView = hostingView
        
        self.warningPanel = panel
    }
    
    private func createBreakWindow(for screen: NSScreen, duration: TimeInterval, onEndBreak: @escaping () -> Void) -> NSWindow {
        let window = OverlayWindow(
            contentRect: screen.frame,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        
        window.level = .statusBar
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hidesOnDeactivate = false
        window.ignoresMouseEvents = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        
        let hostingView = NSHostingView(rootView: BreakOverlayView(
            duration: duration,
            onEndBreak: onEndBreak
        ))
        window.contentView = hostingView
        
        // Elevate window under the mouse to modal level
        if let mouseLocation = NSEvent.mouseLocation as CGPoint?,
           let targetScreen = NSScreen.screens.first(where: { NSMouseInRect(mouseLocation, $0.frame, false) }) {
            if targetScreen == screen {
                window.level = .modalPanel
            }
        }
        
        return window
    }
}
