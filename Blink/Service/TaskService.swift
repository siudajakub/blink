import Foundation

struct HealthyTask: Decodable {
    let id: Int
    let text: String
    let category: String
}

class TaskService {
    static let shared = TaskService()
    
    private let defaultTasks: [HealthyTask] = [
        HealthyTask(id: 1, text: "Look 20 feet away at something green.", category: "Eyes"),
        HealthyTask(id: 2, text: "Close your eyes and roll them clockwise.", category: "Eyes"),
        HealthyTask(id: 3, text: "Stand up and stretch your arms.", category: "Movement"),
        HealthyTask(id: 4, text: "Take a deep breath and hold for 3 seconds.", category: "Breathing"),
        HealthyTask(id: 5, text: "Drink a glass of water.", category: "Hydration"),
        HealthyTask(id: 6, text: "Focus on a distant object for 20 seconds.", category: "Eyes"),
        HealthyTask(id: 7, text: "Rotate your neck gently.", category: "Movement"),
        HealthyTask(id: 8, text: "Blink rapidly for 5 seconds.", category: "Eyes")
    ]
    
    func getRandomTask() -> HealthyTask {
        // Check for custom messages
        if let custom = UserDefaults.standard.stringArray(forKey: UserDefaultsKeys.customMessages), !custom.isEmpty {
            let randomMsg = custom.randomElement()!
            return HealthyTask(id: 0, text: randomMsg, category: "Custom")
        }
        return defaultTasks.randomElement() ?? defaultTasks[0]
    }
}
