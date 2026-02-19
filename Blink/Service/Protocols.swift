import Foundation
import Cocoa

// MARK: - Service Protocols for Dependency Injection

protocol IdleServiceProtocol: Sendable {
    func getSystemIdleTime() -> TimeInterval?
}

@MainActor
protocol SoundServiceProtocol {
    func playBreakStart()
    func playBreakEnd()
    var isEnabled: Bool { get }
}

@MainActor
protocol WindowManaging {
    func showWarningPanel(secondsRemaining: Int, onPostpone: @escaping () -> Void)
    func updateWarningCountdown(_ seconds: Int)
    func hideWarningPanel()
    func showBreakOverlay(duration: TimeInterval, onEndBreak: @escaping () -> Void)
    func hideBreakOverlay()
    func showNotificationWarning(onPostpone: @escaping () -> Void)
}
