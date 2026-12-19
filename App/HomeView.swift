import SwiftUI
import VectorARCore

struct HomeView: View {
    private let cyan = Color(red: 0.18, green: 0.91, blue: 1)

    var body: some View {
        ZStack {
            Color(red: 0.055, green: 0.075, blue: 0.095)
                .ignoresSafeArea()

            VStack(spacing: 18) {
                Image(systemName: "scope")
                    .font(.system(size: 60, weight: .light))
                    .foregroundStyle(cyan)
                    .accessibilityHidden(true)

                Text(ProjectIdentity.displayName)
                    .font(.system(.largeTitle, design: .monospaced, weight: .bold))
                    .foregroundStyle(.white)

                Text("Prototipo tecnico")
                    .font(.headline)
                    .foregroundStyle(cyan)

                Text("Il gioco è in fase di sviluppo.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.75))

                if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
                    Text("Versione \(version)")
                        .font(.caption.monospaced())
                        .foregroundStyle(.white.opacity(0.65))
                }
            }
            .padding(24)
            .multilineTextAlignment(.center)
        }
        .preferredColorScheme(.dark)
    }
}
