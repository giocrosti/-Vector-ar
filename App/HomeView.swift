import SwiftUI
import VectorARCore

struct HomeView: View {
    var body: some View {
        NavigationStack {
            ZStack {
                Color(red: 0.035, green: 0.055, blue: 0.07).ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 26) {
                        Image(systemName: "scope").font(.system(size: 48, weight: .light)).foregroundStyle(.cyan).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(ProjectIdentity.displayName).font(.system(.largeTitle, design: .monospaced, weight: .bold))
                            Text("Prepara la tua arena").font(.title2.weight(.semibold))
                            Text("Scansiona lo spazio con LiDAR per conoscere l’ambiente prima di giocare.").foregroundStyle(.secondary)
                        }
                        NavigationLink {
                            SinglePlayerSetup()
                        } label: {
                            Label("Partita singola", systemImage: "play.fill").frame(maxWidth: .infinity).padding(.vertical, 8)
                        }.buttonStyle(.borderedProminent).tint(.cyan).foregroundStyle(.black)
                        NavigationLink("Cronologia partite") { MatchHistoryScreen() }
                        Label("Prototipo tecnico · Gioco offline in sviluppo", systemImage: "info.circle").font(.footnote).foregroundStyle(.secondary)
                    }.frame(maxWidth: 480, alignment: .leading).padding(28)
                }
            }.navigationBarHidden(true)
        }.preferredColorScheme(.dark)
    }
}
