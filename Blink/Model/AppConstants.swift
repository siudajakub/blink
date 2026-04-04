import Foundation

enum AppConstants {
    enum Timer {
        static let workDurationRange: ClosedRange<Double> = 5...60
        static let breakDurationRange: ClosedRange<Double> = 10...60
        static let postponeDurationRange: ClosedRange<Int> = 2...30
        static let pomodoroLongBreakIntervalRange: ClosedRange<Int> = 2...8
        static let pomodoroLongBreakDurationRange: ClosedRange<Double> = 60...900

        static let defaultWorkDuration: Double = 20
        static let defaultBreakDuration: Double = 20
        static let defaultPostponeDuration: Int = 5
        static let defaultPomodoroLongBreakInterval: Int = 4
        static let defaultPomodoroLongBreakDuration: Double = 300

        static let idleCheckInterval: Int = 10
    }
}

extension Comparable {
    func clamped(to limits: ClosedRange<Self>) -> Self {
        return min(max(self, limits.lowerBound), limits.upperBound)
    }
}
