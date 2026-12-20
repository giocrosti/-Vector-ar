import SwiftUI

/// Original first-person energy weapon with muzzle feedback and reload motion.
struct WeaponFeedback: View {
    let match: PracticeSnapshot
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
                polygon([(0.36, 0.18), (0.64, 0.18), (0.82, 0.72), (0.95, 1), (0.05, 1), (0.18, 0.72)], color: Color(red: 0.10, green: 0.15, blue: 0.19))
                polygon([(0.36, 0.18), (0.43, 0.12), (0.57, 0.12), (0.64, 0.18), (0.61, 0.72), (0.39, 0.72)], color: Color(red: 0.29, green: 0.35, blue: 0.40))
                polygon([(0.36, 0.18), (0.39, 0.72), (0.26, 0.90), (0.19, 0.76)], color: .gray.opacity(0.8))
                polygon([(0.64, 0.18), (0.81, 0.76), (0.74, 0.9), (0.61, 0.72)], color: .gray.opacity(0.8))
                polygon([(0.45, 0.18), (0.55, 0.18), (0.56, 0.65), (0.44, 0.65)], color: .black)
                polygon([(0.475, 0.24), (0.525, 0.24), (0.54, 0.60), (0.46, 0.60)], color: match.needsReload ? .orange : .cyan)
            }
            if fired {
                Circle().fill(.white).frame(width: 10, height: 10)
                    .shadow(color: .cyan, radius: 8)
                    .padding(.top, 9)
            }
        }
        .frame(width: 150, height: 130)
        .rotationEffect(.degrees(reduceMotion ? 0 : match.reloadRemaining > 0 ? -12 : 0), anchor: .bottom)
        .offset(y: reloadOffset + (fired && !reduceMotion ? 7 : 0))
        .padding(.bottom, 45)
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
