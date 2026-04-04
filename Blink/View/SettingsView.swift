import SwiftUI
import ServiceManagement
import UniformTypeIdentifiers

struct SettingsView: View {
    // MARK: - Timer Settings
    @AppStorage("workDurationMinutes") private var workDurationMinutes: Double = AppConstants.Timer.defaultWorkDuration
    @AppStorage("breakDurationSeconds") private var breakDurationSeconds: Double = AppConstants.Timer.defaultBreakDuration
    @AppStorage("warningPosition") private var warningPosition: String = "Top Right"
    @AppStorage("breakIcon") private var breakIcon: String = "leaf.fill"
    @AppStorage("breakBackgroundStyle") private var backgroundStyle: String = "Ultra Thin"
    @AppStorage("warningStyle") private var warningStyle: String = "Elegant"
    @AppStorage("soundEnabled") private var soundEnabled: Bool = true
    @AppStorage("postponeDurationMinutes") private var postponeDurationMinutes: Int = AppConstants.Timer.defaultPostponeDuration
    @AppStorage("useNotificationWarning") private var useNotificationWarning: Bool = false
    @AppStorage("breakAnimation") private var breakAnimation: String = "None"
    
    // MARK: - Pomodoro Settings
    @AppStorage("pomodoroEnabled") private var pomodoroEnabled: Bool = false
    @AppStorage("pomodoroLongBreakInterval") private var pomodoroLongBreakInterval: Int = AppConstants.Timer.defaultPomodoroLongBreakInterval
    @AppStorage("pomodoroLongBreakSeconds") private var pomodoroLongBreakSeconds: Double = AppConstants.Timer.defaultPomodoroLongBreakDuration
    
    // MARK: - State
    @State private var launchAtLogin: Bool = SMAppService.mainApp.status == .enabled
    @State private var newMessage: String = ""
    @State private var customMessages: [String] = UserDefaults.standard.stringArray(forKey: "customMessages") ?? []
    @State private var stats: BreakStats = BreakStats.load()
    @State private var showExportSuccess = false
    @State private var showImportPicker = false
    @State private var showImportSuccess = false
    @State private var showErrorAlert = false
    @State private var errorMessage = ""
    
    let icons = ["leaf.fill", "eye.fill", "heart.fill", "brain.head.profile", "sun.max.fill", "moon.stars.fill"]
    let positions = ["Top Right", "Top Left", "Bottom Right", "Bottom Left", "Center"]
    let styles = ["Ultra Thin", "Dark Blur", "Solid Black", "Solid White", "High Contrast"]
    let warningStyles = ["Elegant", "Compact", "Minimal"]
    let animations = ["None", "Breathing Circle", "Nature Gradient"]
    let postponeOptions = [2, 5, 10]
    
    var body: some View {
        ScrollView {
            Form {
                // MARK: Timer
                Section("Timer Settings") {
                    VStack(alignment: .leading) {
                        Text("Work Duration: \(Int(workDurationMinutes)) min")
                        Slider(value: $workDurationMinutes, in: AppConstants.Timer.workDurationRange, step: 1)
                    }
                    
                    VStack(alignment: .leading) {
                        Text("Break Duration: \(Int(breakDurationSeconds)) sec")
                        Slider(value: $breakDurationSeconds, in: AppConstants.Timer.breakDurationRange, step: 5)
                    }
                    
                    Picker("Postpone Duration", selection: $postponeDurationMinutes) {
                        ForEach(postponeOptions, id: \.self) { min in
                            Text("\(min) min").tag(min)
                        }
                    }
                }
                
                // MARK: Pomodoro
                Section("Pomodoro Mode") {
                    Toggle("Enable Pomodoro", isOn: $pomodoroEnabled)
                    
                    if pomodoroEnabled {
                        Stepper("Long break every \(pomodoroLongBreakInterval) sessions",
                                value: $pomodoroLongBreakInterval, in: AppConstants.Timer.pomodoroLongBreakIntervalRange)
                        
                        VStack(alignment: .leading) {
                            Text("Long Break: \(Int(pomodoroLongBreakSeconds / 60)) min")
                            Slider(value: $pomodoroLongBreakSeconds, in: AppConstants.Timer.pomodoroLongBreakDurationRange, step: 60)
                        }
                    }
                }
                
                // MARK: Visual Style
                Section("Visual Style") {
                    Picker("Break Icon", selection: $breakIcon) {
                        ForEach(icons, id: \.self) { icon in
                            Label(icon, systemImage: icon).tag(icon)
                        }
                    }
                    
                    Picker("Background", selection: $backgroundStyle) {
                        ForEach(styles, id: \.self) { Text($0).tag($0) }
                    }
                    
                    Picker("Break Animation", selection: $breakAnimation) {
                        ForEach(animations, id: \.self) { Text($0).tag($0) }
                    }
                    
                    Picker("Warning Style", selection: $warningStyle) {
                        ForEach(warningStyles, id: \.self) { Text($0).tag($0) }
                    }
                    
                    Picker("Warning Position", selection: $warningPosition) {
                        ForEach(positions, id: \.self) { Text($0).tag($0) }
                    }
                }
                
                // MARK: Sound & Notifications
                Section("Sound & Notifications") {
                    Toggle("Break Sounds", isOn: $soundEnabled)
                    Toggle("Use System Notifications for Warnings", isOn: $useNotificationWarning)
                }
                
                // MARK: Custom Messages
                Section("Custom Messages") {
                    HStack {
                        TextField("New Message...", text: $newMessage)
                        Button("Add") {
                            if !newMessage.isEmpty {
                                customMessages.append(newMessage)
                                UserDefaults.standard.set(customMessages, forKey: "customMessages")
                                newMessage = ""
                            }
                        }
                    }
                    
                    ForEach(customMessages, id: \.self) { msg in
                        HStack {
                            Text(msg).font(.caption).lineLimit(1)
                            Spacer()
                            Button(role: .destructive) {
                                customMessages.removeAll(where: { $0 == msg })
                                UserDefaults.standard.set(customMessages, forKey: "customMessages")
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if !customMessages.isEmpty {
                        Button("Clear All") {
                            customMessages.removeAll()
                            UserDefaults.standard.set(customMessages, forKey: "customMessages")
                        }
                        .foregroundColor(.red)
                    }
                }
                
                // MARK: Statistics
                Section("Today's Stats") {
                    HStack {
                        StatCard(label: "Completed", value: "\(stats.completedToday)", icon: "checkmark.circle.fill", color: .green)
                        StatCard(label: "Skipped", value: "\(stats.skippedToday)", icon: "xmark.circle.fill", color: .red)
                        StatCard(label: "Postponed", value: "\(stats.postponedToday)", icon: "clock.arrow.circlepath", color: .orange)
                    }
                    
                    HStack {
                        Label("Current Streak", systemImage: "flame.fill")
                            .foregroundColor(.orange)
                        Spacer()
                        Text("\(stats.currentStreak) day\(stats.currentStreak == 1 ? "" : "s")")
                            .foregroundColor(.secondary)
                    }
                    
                    HStack {
                        Label("Best Streak", systemImage: "trophy.fill")
                            .foregroundColor(.yellow)
                        Spacer()
                        Text("\(stats.bestStreak) day\(stats.bestStreak == 1 ? "" : "s")")
                            .foregroundColor(.secondary)
                    }
                    
                    // Achievement badges
                    if stats.currentStreak >= 7 {
                        Label("🏆 Week Warrior — 7+ day streak!", systemImage: "star.fill")
                            .foregroundColor(.yellow)
                            .font(.caption)
                    }
                    if stats.bestStreak >= 30 {
                        Label("🥇 Month Master — 30+ day best streak!", systemImage: "crown.fill")
                            .foregroundColor(.purple)
                            .font(.caption)
                    }
                    if stats.completedToday >= 10 {
                        Label("💪 Productive Day — 10+ breaks completed!", systemImage: "bolt.fill")
                            .foregroundColor(.blue)
                            .font(.caption)
                    }
                }
                
                // MARK: System
                Section("System") {
                    Toggle("Launch at Login", isOn: $launchAtLogin)
                        .onChange(of: launchAtLogin) { oldValue, newValue in
                            do {
                                if newValue {
                                    try SMAppService.mainApp.register()
                                } else {
                                    try SMAppService.mainApp.unregister()
                                }
                            } catch {
                                print("Failed to update launch at login: \(error)")
                            }
                        }
                }
                
                // MARK: Export / Import
                Section("Data") {
                    Button("Export Settings…") {
                        exportSettings()
                    }
                    
                    Button("Import Settings…") {
                        showImportPicker = true
                    }
                    
                    if showExportSuccess {
                        Text("✅ Settings exported successfully")
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                    if showImportSuccess {
                        Text("✅ Settings imported successfully")
                            .font(.caption)
                            .foregroundColor(.green)
                    }
                }
                
                // MARK: Debug
                Section("Debug") {
                    Button("Trigger Break Now (Test Mode)") {
                        NotificationCenter.default.post(name: Notification.Name("TriggerBreak"), object: nil)
                    }
                    
                    Button("Reset Statistics") {
                        stats = BreakStats()
                        stats.save()
                    }
                    .foregroundColor(.red)
                }
            }
            .padding()
        }
        .frame(width: 480, height: 640)
        .onAppear {
            stats = BreakStats.load()
        }
        .fileImporter(
            isPresented: $showImportPicker,
            allowedContentTypes: [UTType.json],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                importSettings(from: url)
            }
        }
        .alert("Error", isPresented: $showErrorAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
    }
    
    // MARK: - Export
    
    private func exportSettings() {
        let keys: [String] = [
            "workDurationMinutes", "breakDurationSeconds", "warningPosition",
            "breakIcon", "breakBackgroundStyle", "warningStyle", "soundEnabled",
            "postponeDurationMinutes", "useNotificationWarning", "breakAnimation",
            "pomodoroEnabled", "pomodoroLongBreakInterval", "pomodoroLongBreakSeconds",
            "customMessages"
        ]
        
        var dict: [String: Any] = [:]
        for key in keys {
            if let val = UserDefaults.standard.object(forKey: key) {
                dict[key] = val
            }
        }
        
        guard let data = try? JSONSerialization.data(withJSONObject: dict, options: .prettyPrinted) else { return }
        
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "BlinkSettings.json"
        panel.allowedContentTypes = [UTType.json]
        
        if panel.runModal() == .OK, let url = panel.url {
            do {
                try data.write(to: url, options: .atomic)
                showExportSuccess = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                    showExportSuccess = false
                }
            } catch {
                errorMessage = "Failed to export settings: \(error.localizedDescription)"
                showErrorAlert = true
            }
        }
    }
    
    // MARK: - Import
    
    private func importSettings(from url: URL) {
        guard url.startAccessingSecurityScopedResource() else { return }
        defer { url.stopAccessingSecurityScopedResource() }
        
        guard let data = try? Data(contentsOf: url),
              let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return }
        
        for (key, value) in dict {
            UserDefaults.standard.set(value, forKey: key)
        }
        
        // Refresh local state
        customMessages = UserDefaults.standard.stringArray(forKey: "customMessages") ?? []
        stats = BreakStats.load()
        showImportSuccess = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            showImportSuccess = false
        }
    }
}

// MARK: - Stat Card Component

struct StatCard: View {
    let label: String
    let value: String
    let icon: String
    let color: Color
    
    var body: some View {
        VStack(spacing: 4) {
            Image(systemName: icon)
                .foregroundColor(color)
                .font(.title2)
            Text(value)
                .font(.title3.bold())
            Text(label)
                .font(.caption2)
                .foregroundColor(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
        .background(color.opacity(0.1))
        .cornerRadius(8)
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView()
    }
}
