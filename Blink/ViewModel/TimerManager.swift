import Foundation
import SwiftUI
import Combine

// MARK: - Timer State

enum TimerState: Equatable {
    case working
    case warning   // The countdown before a break
    case onBreak   // Active break
    case paused    // Explicitly paused by user
}

// MARK: - Pomodoro

enum PomodoroPhase: String, Codable {
    case work
    case shortBreak
    case longBreak
}

// MARK: - TimerManager

@MainActor
class TimerManager: ObservableObject {
    // MARK: Published State
    @Published var state: TimerState = .working
    @Published var timeRemaining: TimeInterval = 1200
    @Published var breakStats: BreakStats = BreakStats.load()
    @Published var warningSecondsLeft: Int = 5
    
    // Pomodoro
    @Published var pomodoroPhase: PomodoroPhase = .work
    @Published var pomodoroCount: Int = 0
    
    // Convenience
    var isPaused: Bool { state == .paused }
    
    // MARK: Settings (read from UserDefaults on access)
    
    private var workDuration: TimeInterval {
        let minutes = lastKnownWorkMinutes
        return (minutes > 0 ? minutes : 20) * 60
    }
    private let warningDuration: TimeInterval = 5
    private var breakDuration: TimeInterval {
        let seconds = lastKnownBreakSeconds
        return seconds > 0 ? seconds : 20
    }
    private var postponeDurationMinutes: Int {
        let val = lastKnownPostponeMinutes
        return val > 0 ? val : 5
    }
    private var pomodoroEnabled: Bool {
        lastKnownPomodoroEnabled
    }
    private var pomodoroLongBreakInterval: Int {
        let interval = UserDefaults.standard.integer(forKey: "pomodoroLongBreakInterval")
        let val = interval > 0 ? interval : AppConstants.Timer.defaultPomodoroLongBreakInterval
        return val.clamped(to: AppConstants.Timer.pomodoroLongBreakIntervalRange)
    }
    private var pomodoroLongBreakDuration: TimeInterval {
        let seconds = UserDefaults.standard.double(forKey: "pomodoroLongBreakSeconds")
        let val = seconds > 0 ? seconds : AppConstants.Timer.defaultPomodoroLongBreakDuration
        return val.clamped(to: AppConstants.Timer.pomodoroLongBreakDurationRange)
    }
    private var useNotificationWarning: Bool {
        UserDefaults.standard.bool(forKey: "useNotificationWarning")
    }
    
    private let idleThreshold: TimeInterval = 300
    
    // MARK: Private
    
    private var timer: Timer?
    private var tickCount: Int = 0
    private var stateBeforePause: TimerState = .working
    private var lastKnownWorkMinutes: Double = 0
    private var lastKnownBreakSeconds: Double = 0
    private var lastKnownPostponeMinutes: Int = 0
    private var lastKnownPomodoroEnabled: Bool = false
    
    // Dependencies (injected for testability)
    private let windowManager: WindowManaging
    private let idleService: IdleServiceProtocol
    private let soundService: SoundServiceProtocol
    
    private var debugObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var settingsObserver: NSObjectProtocol?
    
    // MARK: - Init
    
    init(
        windowManager: WindowManaging? = nil,
        idleService: IdleServiceProtocol? = nil,
        soundService: SoundServiceProtocol? = nil,
        autoStart: Bool = true
    ) {
        self.windowManager = windowManager ?? WindowManager.shared
        self.idleService = idleService ?? IdleService.shared
        self.soundService = soundService ?? SoundService.shared
        
        self.lastKnownWorkMinutes = UserDefaults.standard.double(forKey: "workDurationMinutes")
        self.lastKnownBreakSeconds = UserDefaults.standard.double(forKey: "breakDurationSeconds")
        self.lastKnownPostponeMinutes = UserDefaults.standard.integer(forKey: "postponeDurationMinutes")
        self.lastKnownPomodoroEnabled = UserDefaults.standard.bool(forKey: "pomodoroEnabled")
        
        if autoStart {
            startTimer()
            setupObservers()
        }
    }
    
    deinit {
        if let observer = debugObserver {
            NotificationCenter.default.removeObserver(observer)
        }
        if let observer = wakeObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(observer)
        }
        if let observer = settingsObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
    
    // MARK: - Setup
    
    private func setupObservers() {
        // Debug trigger
        debugObserver = NotificationCenter.default.addObserver(
            forName: Notification.Name("TriggerBreak"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            // Since queue is .main, we are on the main thread.
            // Using assumeIsolated avoids creating a new Task.
            MainActor.assumeIsolated {
                self.debugTriggerBreak()
            }
        }
        
        // Wake from sleep — reset timer
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            // Since queue is .main, we are on the main thread.
            MainActor.assumeIsolated {
                print("System woke from sleep — resetting timer")
                self.resetTimer()
            }
        }
        
        // Settings change observation — targeted key checking with coalescing
        settingsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: nil,
            queue: nil // don't use .main to avoid blocking the main thread
        ) { [weak self] _ in
            // Check on a background queue, only dispatch to main if needed
            let currentWork = UserDefaults.standard.double(forKey: "workDurationMinutes")
            let currentBreak = UserDefaults.standard.double(forKey: "breakDurationSeconds")
            let currentPostpone = UserDefaults.standard.integer(forKey: "postponeDurationMinutes")
            let currentPomodoroEnabled = UserDefaults.standard.bool(forKey: "pomodoroEnabled")
            
            Task { @MainActor in
                guard let self else { return }
                guard currentWork != self.lastKnownWorkMinutes ||
                      currentBreak != self.lastKnownBreakSeconds ||
                      currentPostpone != self.lastKnownPostponeMinutes ||
                      currentPomodoroEnabled != self.lastKnownPomodoroEnabled else { return }

                self.lastKnownWorkMinutes = currentWork
                self.lastKnownBreakSeconds = currentBreak
                self.lastKnownPostponeMinutes = currentPostpone
                self.lastKnownPomodoroEnabled = currentPomodoroEnabled
                
                if self.state == .working && self.timeRemaining > self.workDuration {
                    self.timeRemaining = self.workDuration
                }
            }
        }
    }
    
    // MARK: - Debug
    
    private func debugTriggerBreak() {
        print("Debug: Triggering Break Now")
        if state == .paused { state = .working }
        state = .working
        timeRemaining = 5
        transitionToWarning()
    }
    
    // MARK: - Public Actions
    
    func togglePause() {
        if state == .paused {
            state = stateBeforePause
            print("Timer Resumed → \(state)")
        } else {
            stateBeforePause = state
            state = .paused
            print("Timer Paused")
        }
    }
    
    func startTimer() {
        timer?.invalidate()
        state = .working
        tickCount = 0
        timeRemaining = workDuration
        
        // Timer fires on RunLoop.main — tick() is called directly, no Task wrapper needed
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            guard let self else { return }
            // Timer callbacks on RunLoop.main are already on the main thread.
            // Using MainActor.assumeIsolated avoids Task creation overhead every second.
            MainActor.assumeIsolated {
                self.tick()
            }
        }
    }
    
    func postponeBreak() {
        guard state == .warning else {
            print("Postpone ignored — not in warning state (current: \(state))")
            return
        }
        
        let postponeSeconds = TimeInterval(postponeDurationMinutes * 60)
        timeRemaining = postponeSeconds + warningDuration
        state = .working
        
        breakStats.postponedToday += 1
        breakStats.save()
        
        windowManager.hideWarningPanel()
        print("Postponed break by \(postponeDurationMinutes) minutes")
    }
    
    func skipBreak() {
        breakStats.skippedToday += 1
        breakStats.save()
        resetTimer()
    }
    
    func resetTimer() {
        startTimer()
        windowManager.hideWarningPanel()
        windowManager.hideBreakOverlay()
    }
    
    // MARK: - Timer Tick
    
    private func tick() {
        guard state != .paused else { return }
        
        // Check idle every 10 seconds
        tickCount += 1
        if tickCount >= 10 {
            tickCount = 0
            if let idleTime = idleService.getSystemIdleTime(), idleTime > idleThreshold {
                if state == .working && timeRemaining < workDuration {
                    print("User idle for \(Int(idleTime))s. Resetting timer.")
                    timeRemaining = workDuration
                }
                return
            }
        }
        
        guard timeRemaining > 0 else {
            handleTimerComplete()
            return
        }
        
        // Transition Working → Warning
        if state == .working && timeRemaining <= warningDuration {
            transitionToWarning()
        }
        
        // Update published countdown for menu bar display
        if state == .warning {
            warningSecondsLeft = max(0, Int(timeRemaining))
        }
        
        timeRemaining -= 1
    }
    
    // MARK: - State Transitions
    
    private func transitionToWarning() {
        guard state == .working else { return }
        state = .warning
        warningSecondsLeft = Int(warningDuration)
        print("Transition to Warning State")
        
        if useNotificationWarning {
            windowManager.showNotificationWarning(onPostpone: { [weak self] in
                self?.postponeBreak()
            })
        } else {
            windowManager.showWarningPanel(
                secondsRemaining: warningSecondsLeft,
                onPostpone: { [weak self] in
                    self?.postponeBreak()
                }
            )
        }
    }
    
    private func handleTimerComplete() {
        switch state {
        case .warning:
            startBreak()
        case .onBreak:
            finishBreak()
        case .working:
            startBreak()
        case .paused:
            break
        }
    }
    
    func startBreak() {
        state = .onBreak
        
        let currentBreakDuration: TimeInterval
        if pomodoroEnabled && (pomodoroCount + 1) % pomodoroLongBreakInterval == 0 {
            currentBreakDuration = pomodoroLongBreakDuration
            pomodoroPhase = .longBreak
        } else {
            currentBreakDuration = breakDuration
            if pomodoroEnabled { pomodoroPhase = .shortBreak }
        }
        
        timeRemaining = currentBreakDuration
        print("Starting Break (\(Int(currentBreakDuration))s)")
        soundService.playBreakStart()
        
        windowManager.hideWarningPanel()
        windowManager.showBreakOverlay(duration: currentBreakDuration, onEndBreak: { [weak self] in
            self?.finishBreak()
        })
    }
    
    func finishBreak() {
        breakStats.completedToday += 1
        breakStats.save()
        
        if pomodoroEnabled {
            pomodoroCount += 1
            pomodoroPhase = .work
        }
        
        state = .working
        timeRemaining = workDuration
        print("Finishing Break (Total completed today: \(breakStats.completedToday))")
        soundService.playBreakEnd()
        
        windowManager.hideBreakOverlay()
    }
}
