import SwiftUI

/// Original first-person energy weapon with muzzle feedback and reload motion.
struct WeaponFeedback: View {
    let match: PracticeSnapshot
    var aiming = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var fired = false

    private var reloadOffset: CGFloat {
        guard match.reloadRemaining > 0, !reduceMotion else { return 0 }
        return CGFloat(sin(match.reloadProgress * .pi)) * 65
    }

    var body: some View {
        ZStack(alignment: .top) {
            Canvas { context, size in
                let w = size.width
                let h = size.height
                func polygon(_ points: [(CGFloat, CGFloat)], color: Color) {
                    var path = Path()
                    guard let first = points.first else { return }
                    path.move(to: CGPoint(x: first.0 * w, y: first.1 * h))
                    for point in points.dropFirst() { path.addLine(to: CGPoint(x: point.0 * w, y: point.1 * h)) }
                    path.closeSubpath()
                    context.fill(path, with: .color(color))
                    context.stroke(path, with: .color(.black.opacity(0.85)), lineWidth: 1)
                }
                // Layered receiver and grip, drawn in perspective toward the sight.
                polygon([(0.34, 0.70), (0.66, 0.70), (0.72, 1), (0.28, 1)], color: Color(red: 0.07, green: 0.08, blue: 0.09))
                polygon([(0.40, 0.78), (0.60, 0.78), (0.64, 1), (0.36, 1)], color: Color(red: 0.18, green: 0.19, blue: 0.20))
                polygon([(0.36, 0.18), (0.64, 0.18), (0.82, 0.72), (0.95, 1), (0.05, 1), (0.18, 0.72)], color: Color(red: 0.10, green: 0.15, blue: 0.19))
                polygon([(0.36, 0.18), (0.43, 0.12), (0.57, 0.12), (0.64, 0.18), (0.61, 0.72), (0.39, 0.72)], color: Color(red: 0.29, green: 0.35, blue: 0.40))
                polygon([(0.36, 0.18), (0.39, 0.72), (0.26, 0.90), (0.19, 0.76)], color: .gray.opacity(0.8))
                polygon([(0.64, 0.18), (0.81, 0.76), (0.74, 0.9), (0.61, 0.72)], color: .gray.opacity(0.8))
                polygon([(0.45, 0.18), (0.55, 0.18), (0.56, 0.65), (0.44, 0.65)], color: .black)
                polygon([(0.30, 0.60), (0.38, 0.57), (0.39, 0.64), (0.28, 0.68)], color: .white.opacity(0.24))
                polygon([(0.62, 0.57), (0.70, 0.60), (0.72, 0.68), (0.61, 0.64)], color: .white.opacity(0.15))
                // Open metal sight: its notch sits at the center of the view when aiming.
                polygon([(0.40, 0.16), (0.40, 0.03), (0.45, 0.03), (0.45, 0.11), (0.55, 0.11), (0.55, 0.03), (0.60, 0.03), (0.60, 0.16)], color: Color(red: 0.48, green: 0.51, blue: 0.53))
                polygon([(0.49, 0.08), (0.51, 0.08), (0.51, 0.14), (0.49, 0.14)], color: .cyan.opacity(0.85))
                polygon([(0.475, 0.24), (0.525, 0.24), (0.54, 0.60), (0.46, 0.60)], color: match.needsReload ? .orange : .cyan)
            }
            if fired {
                Circle().fill(.white).frame(width: 10, height: 10)
                    .shadow(color: .cyan, radius: 8)
                    .padding(.top, 9)
            }
        }
        .frame(width: 210, height: 210)
        .rotationEffect(.degrees(reduceMotion ? 0 : match.reloadRemaining > 0 ? -12 : 0), anchor: .bottom)
        .offset(y: reloadOffset + (fired && !reduceMotion ? 7 : 0))
        .offset(y: aiming ? 0 : 30)
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.18), value: aiming)

        .animation(reduceMotion ? nil : .easeInOut(duration: 0.12), value: reloadOffset)
        .animation(reduceMotion ? nil : .easeOut(duration: 0.08), value: fired)
        .task(id: match.shotSequence) {
            guard match.shotSequence > 0 else { return }
            fired = true
            try? await Task.sleep(for: .milliseconds(120))
            if !Task.isCancelled { fired = false }
        }
        .opacity(match.paused ? 0.45 : 1)
    }
}
