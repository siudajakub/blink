import SwiftUI

struct WarningView: View {
    let initialSeconds: Int
    var onPostpone: () -> Void
    @AppStorage(UserDefaultsKeys.warningStyle) private var warningStyle: String = "Elegant"
    @State private var secondsRemaining: Int
    
    // Internal countdown timer
    @State private var countdownTimer: Timer?
    
    init(secondsRemaining: Int, onPostpone: @escaping () -> Void) {
        self.initialSeconds = secondsRemaining
        self.onPostpone = onPostpone
        self._secondsRemaining = State(initialValue: secondsRemaining)
    }
    
    var body: some View {
        Group {
            if warningStyle == "Minimal" {
                minimalStyle
            } else if warningStyle == "Compact" {
                compactStyle
            } else {
                elegantStyle
            }
        }
        .padding()
        .background(.regularMaterial)
        .cornerRadius(12)
        .shadow(radius: 5)
        .onAppear {
            startCountdown()
        }
        .onDisappear {
            countdownTimer?.invalidate()
        }
    }
    
    private func startCountdown() {
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            if secondsRemaining > 0 {
                secondsRemaining -= 1
            } else {
                countdownTimer?.invalidate()
            }
        }
    }
    
    private var elegantStyle: some View {
        HStack {
            Image(systemName: "eye.trianglebadge.exclamationmark")
                .font(.title)
                .foregroundColor(.yellow)
            
            VStack(alignment: .leading) {
                Text("Break in \(secondsRemaining)s")
                    .font(.headline)
                    .monospacedDigit()
                Text("Ready to look away?")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            Spacer()
            
            Button("Postpone") {
                countdownTimer?.invalidate()
                onPostpone()
            }
            .buttonStyle(.bordered)
        }
    }
    
    private var compactStyle: some View {
        HStack(spacing: 15) {
            Text("Break in \(secondsRemaining)s")
                .font(.system(.body, design: .rounded).bold())
                .monospacedDigit()
            
            Button("Postpone") {
                countdownTimer?.invalidate()
                onPostpone()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.small)
            .tint(.yellow)
        }
    }
    
    private var minimalStyle: some View {
        VStack(spacing: 8) {
            Image(systemName: "timer")
                .font(.largeTitle)
                .foregroundColor(.yellow)
            Text("\(secondsRemaining)s")
                .font(.caption.bold())
                .monospacedDigit()
        }
        .onTapGesture {
            countdownTimer?.invalidate()
            onPostpone()
        }
    }
}

struct WarningView_Previews: PreviewProvider {
    static var previews: some View {
        WarningView(secondsRemaining: 4, onPostpone: {})
            .frame(width: 300, height: 80)
    }
}
