import XCTest
@testable import Blink

// MARK: - Mock Services

final class MockWindowManager: WindowManaging {
    var showWarningCalled = false
    var hideWarningCalled = false
    var showBreakCalled = false
    var hideBreakCalled = false
    var lastWarningSeconds: Int?
    var lastBreakDuration: TimeInterval?
    var showNotificationCalled = false
    
    func showWarningPanel(secondsRemaining: Int, onPostpone: @escaping () -> Void) {
        showWarningCalled = true
        lastWarningSeconds = secondsRemaining
    }
    func updateWarningCountdown(_ seconds: Int) {
        lastWarningSeconds = seconds
    }
    func hideWarningPanel() { hideWarningCalled = true }
    func showBreakOverlay(duration: TimeInterval, onEndBreak: @escaping () -> Void) {
        showBreakCalled = true
        lastBreakDuration = duration
    }
    func hideBreakOverlay() { hideBreakCalled = true }
    func showNotificationWarning(onPostpone: @escaping () -> Void) {
        showNotificationCalled = true
    }
}

final class MockIdleService: IdleServiceProtocol {
    var idleTime: TimeInterval? = nil
    nonisolated func getSystemIdleTime() -> TimeInterval? { return idleTime }
}

final class MockSoundService: SoundServiceProtocol {
    var isEnabled: Bool = true
    var breakStartPlayed = false
    var breakEndPlayed = false
    
    func playBreakStart() { breakStartPlayed = true }
    func playBreakEnd() { breakEndPlayed = true }
}

// MARK: - Tests

@MainActor
final class BlinkTests: XCTestCase {
    var timerManager: TimerManager!
    var mockWindow: MockWindowManager!
    var mockIdle: MockIdleService!
    var mockSound: MockSoundService!
    
    override func setUp() {
        super.setUp()
        mockWindow = MockWindowManager()
        mockIdle = MockIdleService()
        mockSound = MockSoundService()
        
        timerManager = TimerManager(
            windowManager: mockWindow,
            idleService: mockIdle,
            soundService: mockSound,
            autoStart: false
        )
    }
    
    // MARK: Initial State
    
    func testInitialState() {
        XCTAssertEqual(timerManager.state, .working)
        XCTAssertFalse(timerManager.isPaused)
    }
    
    // MARK: TaskService (isolated from UserDefaults)
    
    func testTaskServiceReturnsValidTask() {
        // Clear any custom messages to test default behavior
        let testDefaults = UserDefaults.standard
        let savedMessages = testDefaults.stringArray(forKey: "customMessages")
        testDefaults.removeObject(forKey: "customMessages")
        
        let task = TaskService.shared.getRandomTask()
        XCTAssertFalse(task.text.isEmpty)
        XCTAssertTrue(
            ["Eyes", "Movement", "Breathing", "Hydration"].contains(task.category),
            "Expected default category but got '\(task.category)'"
        )
        
        // Restore
        if let saved = savedMessages {
            testDefaults.set(saved, forKey: "customMessages")
        }
    }
    
    func testTaskServiceWithCustomMessages() {
        let testDefaults = UserDefaults.standard
        let savedMessages = testDefaults.stringArray(forKey: "customMessages")
        
        testDefaults.set(["Test custom message"], forKey: "customMessages")
        let task = TaskService.shared.getRandomTask()
        XCTAssertEqual(task.category, "Custom")
        XCTAssertEqual(task.text, "Test custom message")
        
        // Restore
        if let saved = savedMessages {
            testDefaults.set(saved, forKey: "customMessages")
        } else {
            testDefaults.removeObject(forKey: "customMessages")
        }
    }
    
    // MARK: Timer Reset
    
    func testTimerReset() {
        timerManager.timeRemaining = 100
        timerManager.resetTimer()
        XCTAssertEqual(timerManager.state, .working)
        XCTAssertTrue(mockWindow.hideWarningCalled)
        XCTAssertTrue(mockWindow.hideBreakCalled)
    }
    
    // MARK: Pause / Resume
    
    func testTogglePause() {
        timerManager.startTimer()
        XCTAssertEqual(timerManager.state, .working)
        
        timerManager.togglePause()
        XCTAssertTrue(timerManager.isPaused)
        XCTAssertEqual(timerManager.state, .paused)
        
        timerManager.togglePause()
        XCTAssertFalse(timerManager.isPaused)
        XCTAssertEqual(timerManager.state, .working)
    }
    
    // MARK: Postpone Guard
    
    func testPostponeOnlyInWarningState() {
        timerManager.startTimer()
        let initialTime = timerManager.timeRemaining
        
        // Postpone during .working — should be ignored
        timerManager.postponeBreak()
        XCTAssertEqual(timerManager.timeRemaining, initialTime,
                       "Postpone should be ignored when not in warning state")
    }
    
    // MARK: Break Stats
    
    func testBreakStatsIncrementOnFinish() {
        let initialCompleted = timerManager.breakStats.completedToday
        timerManager.startBreak()
        timerManager.finishBreak()
        XCTAssertEqual(timerManager.breakStats.completedToday, initialCompleted + 1)
        XCTAssertTrue(mockSound.breakStartPlayed)
        XCTAssertTrue(mockSound.breakEndPlayed)
    }
    
    func testSkipBreakTracksStats() {
        let initialSkipped = timerManager.breakStats.skippedToday
        timerManager.skipBreak()
        XCTAssertEqual(timerManager.breakStats.skippedToday, initialSkipped + 1)
    }
    
    // MARK: BreakStats Model
    
    func testBreakStatsResetIfNewDay() {
        var stats = BreakStats()
        stats.completedToday = 5
        stats.skippedToday = 2
        stats.lastResetDate = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        
        stats.resetIfNewDay()
        
        XCTAssertEqual(stats.completedToday, 0)
        XCTAssertEqual(stats.skippedToday, 0)
    }

    // MARK: - Tick Idle Reset

    func testTickIdleReset_TriggersReset_WhenUserIdle() {
        timerManager.startTimer()
        timerManager.timeRemaining = 100 // Simulate some time elapsed

        // Mock idle time above threshold (300)
        mockIdle.idleTime = 350

        // Call tick 9 times - shouldn't check idle
        for _ in 0..<9 {
            timerManager.tick()
        }
        XCTAssertEqual(timerManager.timeRemaining, 91)

        // Call tick the 10th time - should check idle and reset
        timerManager.tick()

        // Work duration is default 20 minutes (1200 seconds)
        XCTAssertEqual(timerManager.timeRemaining, 1200, "Timer should reset to work duration when user is idle")
    }

    func testTickIdleReset_IgnoresReset_WhenIdleTimeBelowThreshold() {
        timerManager.startTimer()
        timerManager.timeRemaining = 100

        // Mock idle time below threshold
        mockIdle.idleTime = 150

        // Call tick 10 times
        for _ in 0..<10 {
            timerManager.tick()
        }

        XCTAssertEqual(timerManager.timeRemaining, 90, "Timer should decrement normally when idle time is below threshold")
    }

    func testTickIdleReset_IgnoresReset_WhenNotInWorkingState() {
        timerManager.startTimer()
        timerManager.timeRemaining = 100

        // Change state to warning
        timerManager.state = .warning

        // Mock idle time above threshold
        mockIdle.idleTime = 350

        // Call tick 10 times
        for _ in 0..<10 {
            timerManager.tick()
        }

        XCTAssertEqual(timerManager.timeRemaining, 90, "Timer should not reset if not in working state, even if idle time is high")
    }
}
