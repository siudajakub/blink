import SwiftUI

@main
struct BlinkApp: App {
    @StateObject private var timerManager = TimerManager()
    @AppStorage("postponeDurationMinutes") private var postponeDurationMinutes: Int = 5
    
    var body: some Scene {
        MenuBarExtra {
            // Next break / current state info
            Text(menuStatusText)
                .font(.headline)
            
            Divider()
            
            Button(timerManager.isPaused ? "Resume Timer" : "Pause Timer") {
                timerManager.togglePause()
            }
            .keyboardShortcut("p", modifiers: [.command, .shift])
            
            Button("Skip This Break") {
                timerManager.skipBreak()
            }
            
            Button("Postpone (\(postponeLabel))") {
                timerManager.postponeBreak()
            }
            .disabled(timerManager.state != .warning)
            
            Divider()
            
            Button("Reset Timer") {
                timerManager.resetTimer()
            }
            
            Divider()
            
            SettingsLink {
                Text("Settings...")
            }
            .keyboardShortcut(",", modifiers: .command)
            
            Divider()
            
            Button("GitHub Repository...") {
                if let url = URL(string: "https://github.com/jakub/blink") {
                    NSWorkspace.shared.open(url)
                }
            }
            
            Divider()
            
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
        } label: {
            HStack(spacing: 2) {
                Image(systemName: menuBarIcon)
                if timerManager.state == .working {
                    Text(formatTime(timerManager.timeRemaining))
                        .monospacedDigit()
                } else if timerManager.state == .warning {
                    Text("\(timerManager.warningSecondsLeft)s")
                        .monospacedDigit()
                }
            }
        }
        .menuBarExtraStyle(.menu)
        
        Settings {
            SettingsView()
        }
    }
    
    // MARK: - Helpers
    
    private var menuBarIcon: String {
        switch timerManager.state {
        case .working:
            return "eye"
        case .warning:
            return "exclamationmark.triangle.fill"
        case .onBreak:
            return "eye.slash.fill"
        case .paused:
            return "pause.circle.fill"
        }
    }
    
    private var menuStatusText: String {
        switch timerManager.state {
        case .working:
            return "Next break in \(formatTime(timerManager.timeRemaining))"
        case .warning:
            return "Break starting in \(timerManager.warningSecondsLeft)s..."
        case .onBreak:
            return "On break — \(formatTime(timerManager.timeRemaining)) left"
        case .paused:
            return "⏸ Paused — \(formatTime(timerManager.timeRemaining)) remaining"
        }
    }
    
    private var postponeLabel: String {
        "\(postponeDurationMinutes > 0 ? postponeDurationMinutes : 5)m"
    }
    
    private func formatTime(_ seconds: TimeInterval) -> String {
        let m = Int(seconds) / 60
        let s = Int(seconds) % 60
        if m > 0 {
            return "\(m)m"
        } else {
            return "\(s)s"
        }
    }
}
