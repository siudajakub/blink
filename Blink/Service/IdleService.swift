import Foundation
import IOKit

class IdleService: IdleServiceProtocol {
    static let shared = IdleService()
    
    /// Returns the number of seconds the system has been idle
    nonisolated func getSystemIdleTime() -> TimeInterval? {
        var iterator: io_iterator_t = 0
        defer { 
            if iterator != 0 {
                IOObjectRelease(iterator)
            }
        }
        
        let matching = IOServiceMatching("IOHIDSystem")
        if IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS {
            let entry: io_registry_entry_t = IOIteratorNext(iterator)
            defer { 
                if entry != 0 {
                    IOObjectRelease(entry)
                }
            }
            
            if entry != 0 {
                var unmanagedDict: Unmanaged<CFMutableDictionary>? = nil
                if IORegistryEntryCreateCFProperties(entry, &unmanagedDict, kCFAllocatorDefault, 0) == KERN_SUCCESS {
                    if let dict = unmanagedDict?.takeRetainedValue() as? [String: Any],
                       let idleTime = dict["HIDIdleTime"] as? Int64 {
                        // HIDIdleTime is in nanoseconds
                        return TimeInterval(idleTime) / 1_000_000_000
                    }
                }
            }
        }
        return nil
    }
}
