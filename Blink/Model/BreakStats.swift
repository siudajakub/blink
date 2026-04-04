import Foundation

/// Tracks daily break statistics and streaks
struct BreakStats: Codable {
    var completedToday: Int = 0
    var skippedToday: Int = 0
    var postponedToday: Int = 0
    var lastResetDate: Date = Date()
    
    // Streak tracking
    var currentStreak: Int = 0 // Days in a row with ≥1 completed break
    var bestStreak: Int = 0
    var lastStreakDate: Date? = nil
    
    /// Reset daily counters if it's a new day
    mutating func resetIfNewDay() {
        let calendar = Calendar.current
        if !calendar.isDateInToday(lastResetDate) {
            // Check streak before resetting
            if completedToday > 0 {
                let yesterdayFromReset = calendar.date(byAdding: .day, value: -1, to: lastResetDate)
                if let last = lastStreakDate, let prevDay = yesterdayFromReset, calendar.isDate(last, inSameDayAs: prevDay) {
                    currentStreak += 1
                } else {
                    currentStreak = 1
                }
                bestStreak = max(bestStreak, currentStreak)
                lastStreakDate = lastResetDate
            } else if completedToday == 0 && skippedToday == 0 && postponedToday == 0 {
                // No activity — don't break streak (might have been a day off)
            } else {
                // Had activity but no completions — streak broken
                currentStreak = 0
            }
            
            completedToday = 0
            skippedToday = 0
            postponedToday = 0
            lastResetDate = Date()
        }
    }
    
    // MARK: - Persistence
    
    static let storageKey = "breakStats"
    
    static func load() -> BreakStats {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              var stats = try? JSONDecoder().decode(BreakStats.self, from: data) else {
            return BreakStats()
        }
        stats.resetIfNewDay()
        return stats
    }
    
    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Self.storageKey)
        }
    }
}
