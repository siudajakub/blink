import Cocoa
import AVFoundation

class SoundService: SoundServiceProtocol {
    static let shared = SoundService()
    
    /// Controls whether sounds are played; backed by UserDefaults
    var soundEnabled: Bool {
        // Default true if key not set
        if UserDefaults.standard.object(forKey: "soundEnabled") == nil { return true }
        return UserDefaults.standard.bool(forKey: "soundEnabled")
    }
    
    var isEnabled: Bool { soundEnabled }
    
    // System sounds — gentle and non-intrusive
    private let breakStartSound = NSSound(named: "Glass")
    private let breakEndSound = NSSound(named: "Bottle")
    
    // Cache DND UserDefaults suite
    private let dndDefaults = UserDefaults(suiteName: "com.apple.notificationcenterui")

    func playBreakStart() {
        guard soundEnabled else { return }
        guard !isFocusActive() else { return }
        breakStartSound?.volume = 0.5
        breakStartSound?.play()
    }
    
    func playBreakEnd() {
        guard soundEnabled else { return }
        guard !isFocusActive() else { return }
        breakEndSound?.volume = 0.5
        breakEndSound?.play()
    }
    
    /// Check if macOS Do Not Disturb / Focus mode is active
    private func isFocusActive() -> Bool {
        // Read DND state from UserDefaults notification center domain
        return dndDefaults?.bool(forKey: "doNotDisturb") ?? false
    }
}
