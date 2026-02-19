import SwiftUI

struct BreakOverlayView: View {
    @State private var tip: String = "Look 20 feet away at something green."
    @State private var progress: CGFloat = 1.0
    @State private var breathScale: CGFloat = 1.0
    @State private var gradientPhase: CGFloat = 0.0
    
    var duration: TimeInterval
    var onEndBreak: () -> Void
    
    @AppStorage(UserDefaultsKeys.breakIcon) private var breakIcon: String = "leaf.fill"
    @AppStorage(UserDefaultsKeys.breakBackgroundStyle) private var backgroundStyle: String = "Ultra Thin"
    @AppStorage(UserDefaultsKeys.breakAnimation) private var breakAnimation: String = "None"
    
    @Environment(\.accessibilityReduceMotion) var reduceMotion
    
    var body: some View {
        ZStack {
            // Background
            backgroundView
                .ignoresSafeArea()
            
            // Optional animated gradient overlay
            if breakAnimation == "Nature Gradient" && !reduceMotion {
                LinearGradient(
                    colors: [
                        Color.green.opacity(0.15),
                        Color.blue.opacity(0.1),
                        Color.teal.opacity(0.12)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .hueRotation(.degrees(gradientPhase * 60))
                .ignoresSafeArea()
            }
            
            VStack(spacing: 40) {
                ZStack {
                    // Progress Circle
                    Circle()
                        .stroke(lineWidth: 8)
                        .opacity(0.1)
                        .foregroundColor(.primary)
                    
                    Circle()
                        .trim(from: 0.0, to: progress)
                        .stroke(style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .foregroundColor(.green)
                        .rotationEffect(Angle(degrees: 270.0))
                    
                    // Breathing animation or static icon
                    Image(systemName: breakIcon)
                        .font(.system(size: 60))
                        .foregroundColor(.green)
                        .shadow(color: .black.opacity(0.2), radius: 5, x: 0, y: 5)
                        .scaleEffect(breakAnimation == "Breathing Circle" && !reduceMotion ? breathScale : 1.0)
                }
                .frame(width: 150, height: 150)
                
                VStack(spacing: 15) {
                    Text("Rest Your Eyes")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundColor(.primary)
                        .shadow(color: .black.opacity(0.1), radius: 2)
                        .accessibilityAddTraits(.isHeader)
                    
                    Text(tip)
                        .font(.title2)
                        .multilineTextAlignment(.center)
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 60)
                        .accessibilityLabel("Health tip: \(tip)")
                }
                
                Button("End Break Early") {
                    onEndBreak()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .tint(.gray)
                .padding(.top, 20)
                .accessibilityHint("Double-tap to end the break early and return to work")
            }
        }
        .accessibilityElement(children: .contain)
        .onAppear {
            tip = TaskService.shared.getRandomTask().text
            progress = 1.0
            
            // Progress ring animation synced to actual break duration
            if !reduceMotion {
                withAnimation(.linear(duration: duration)) {
                    progress = 0.0
                }
            } else {
                progress = 0.0
            }
            
            // Breathing animation
            if breakAnimation == "Breathing Circle" && !reduceMotion {
                withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) {
                    breathScale = 1.15
                }
            }
            
            // Nature gradient animation
            if breakAnimation == "Nature Gradient" && !reduceMotion {
                withAnimation(.linear(duration: 10).repeatForever(autoreverses: true)) {
                    gradientPhase = 1.0
                }
            }
        }
    }
    
    @ViewBuilder
    private var backgroundView: some View {
        switch backgroundStyle {
        case "Solid Black":
            Color.black
        case "Solid White":
            Color.white
        case "Dark Blur":
            Rectangle().fill(.thinMaterial)
        case "High Contrast":
            Color.black.opacity(0.95)
        default:
            Rectangle().fill(.ultraThinMaterial)
        }
    }
}

struct BreakOverlayView_Previews: PreviewProvider {
    static var previews: some View {
        BreakOverlayView(duration: 20, onEndBreak: {})
    }
}
