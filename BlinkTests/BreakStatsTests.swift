import XCTest
@testable import Blink

final class BreakStatsTests: XCTestCase {

    // MARK: - Setup & Teardown

    override func setUp() {
        super.setUp()
        // Ensure starting with clean slate for persistence tests
        UserDefaults.standard.removeObject(forKey: BreakStats.storageKey)
    }

    override func tearDown() {
        // Clean up after persistence tests
        UserDefaults.standard.removeObject(forKey: BreakStats.storageKey)
        super.tearDown()
    }

    // MARK: - Persistence Tests

    func testLoadEmptyReturnsDefault() {
        let stats = BreakStats.load()
        XCTAssertEqual(stats.completedToday, 0)
        XCTAssertEqual(stats.skippedToday, 0)
        XCTAssertEqual(stats.postponedToday, 0)
        XCTAssertEqual(stats.currentStreak, 0)
        XCTAssertEqual(stats.bestStreak, 0)
        XCTAssertNil(stats.lastStreakDate)
    }

    func testSaveAndLoad() {
        var stats = BreakStats()
        stats.completedToday = 5
        stats.skippedToday = 2
        stats.postponedToday = 1
        stats.currentStreak = 3
        stats.bestStreak = 7
        let streakDate = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        stats.lastStreakDate = streakDate

        // Use a reset date of today so load() doesn't reset it
        stats.lastResetDate = Date()

        stats.save()

        let loadedStats = BreakStats.load()
        XCTAssertEqual(loadedStats.completedToday, 5)
        XCTAssertEqual(loadedStats.skippedToday, 2)
        XCTAssertEqual(loadedStats.postponedToday, 1)
        XCTAssertEqual(loadedStats.currentStreak, 3)
        XCTAssertEqual(loadedStats.bestStreak, 7)

        // Date precision can sometimes cause issues with direct equality after Codable,
        // so checking if they represent the same date.
        XCTAssertNotNil(loadedStats.lastStreakDate)
        if let loadedDate = loadedStats.lastStreakDate {
             XCTAssertEqual(loadedDate.timeIntervalSince1970, streakDate.timeIntervalSince1970, accuracy: 1.0)
        }
    }

    func testLoadResetsIfNewDay() {
        var stats = BreakStats()
        stats.completedToday = 5
        stats.lastResetDate = Calendar.current.date(byAdding: .day, value: -1, to: Date())!
        stats.save()

        let loadedStats = BreakStats.load()

        // Values should be reset
        XCTAssertEqual(loadedStats.completedToday, 0)
        // Ensure streak was calculated during load
        XCTAssertEqual(loadedStats.currentStreak, 1)
    }

    // MARK: - Streak Logic Edge Cases

    func testResetIfNewDaySameDayNoOp() {
        var stats = BreakStats()
        stats.completedToday = 3
        stats.currentStreak = 5
        stats.lastResetDate = Date()

        stats.resetIfNewDay()

        XCTAssertEqual(stats.completedToday, 3)
        XCTAssertEqual(stats.currentStreak, 5)
    }

    func testResetIfNewDayIncrementsStreak() {
        var stats = BreakStats()
        let calendar = Calendar.current
        let today = Date()
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let twoDaysAgo = calendar.date(byAdding: .day, value: -2, to: today)!

        // Simulating the state as if the app was used yesterday
        stats.completedToday = 2
        stats.lastResetDate = yesterday
        stats.lastStreakDate = twoDaysAgo
        stats.currentStreak = 4
        stats.bestStreak = 5

        // Now it's today and resetIfNewDay is called
        stats.resetIfNewDay()

        XCTAssertEqual(stats.completedToday, 0)
        XCTAssertEqual(stats.currentStreak, 5)
        XCTAssertEqual(stats.bestStreak, 5)
        // Check same day to avoid precision issues
        XCTAssertTrue(calendar.isDate(stats.lastStreakDate!, inSameDayAs: yesterday))
    }

    func testResetIfNewDayMaintainsStreakOnDayOff() {
        var stats = BreakStats()
        let calendar = Calendar.current
        let today = Date()
        let twoDaysAgo = calendar.date(byAdding: .day, value: -2, to: today)!
        let threeDaysAgo = calendar.date(byAdding: .day, value: -3, to: today)!

        // App was used three days ago, missed yesterday and the day before, opened today.
        // Or wait, let's simulate: opened today, last reset date was 2 days ago.
        // During those 2 days, completedToday = 0, skipped = 0, postponed = 0.
        stats.completedToday = 0
        stats.skippedToday = 0
        stats.postponedToday = 0
        stats.lastResetDate = twoDaysAgo
        stats.lastStreakDate = threeDaysAgo
        stats.currentStreak = 10
        stats.bestStreak = 10

        stats.resetIfNewDay()

        XCTAssertEqual(stats.currentStreak, 10, "Streak should not break if there was no activity")
        XCTAssertEqual(stats.lastStreakDate, threeDaysAgo, "lastStreakDate should not change on a day off")
    }

    func testResetIfNewDayBreaksStreakOnActivityWithoutCompletion() {
        var stats = BreakStats()
        let calendar = Calendar.current
        let today = Date()
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let twoDaysAgo = calendar.date(byAdding: .day, value: -2, to: today)!

        // Yesterday we opened the app and skipped a break, but completed none.
        stats.completedToday = 0
        stats.skippedToday = 1
        stats.postponedToday = 0
        stats.lastResetDate = yesterday
        stats.lastStreakDate = twoDaysAgo
        stats.currentStreak = 10

        stats.resetIfNewDay()

        XCTAssertEqual(stats.currentStreak, 0, "Streak should break if there was activity but no completions")
    }

    func testResetIfNewDayStartsNewStreakIfGap() {
        var stats = BreakStats()
        let calendar = Calendar.current
        let today = Date()
        let yesterday = calendar.date(byAdding: .day, value: -1, to: today)!
        let threeDaysAgo = calendar.date(byAdding: .day, value: -3, to: today)!

        // We completed a break yesterday, but our last streak date was 3 days ago (gap)
        stats.completedToday = 1
        stats.lastResetDate = yesterday
        stats.lastStreakDate = threeDaysAgo
        stats.currentStreak = 5

        stats.resetIfNewDay()

        XCTAssertEqual(stats.currentStreak, 1, "Streak should reset to 1 if there is a gap between lastStreakDate and the day preceding lastResetDate")
        XCTAssertTrue(calendar.isDate(stats.lastStreakDate!, inSameDayAs: yesterday))
    }
}
