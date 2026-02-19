import XCTest
@testable import Blink

final class PerformanceTests: XCTestCase {

    /// This test demonstrates the overhead of reading from UserDefaults vs using a cached value.
    /// In a UI update loop that runs every second, this overhead can add up.
    func testUserDefaultsVsCachePerformance() {
        let iterations = 100_000
        let key = "testPerformanceKey"
        UserDefaults.standard.set(42, forKey: key)

        measure {
            for _ in 0..<iterations {
                _ = UserDefaults.standard.integer(forKey: key)
            }
        }
    }

    func testCachedValuePerformance() {
        let iterations = 100_000
        let cachedValue = 42

        measure {
            for _ in 0..<iterations {
                _ = cachedValue
            }
        }
    }
}
