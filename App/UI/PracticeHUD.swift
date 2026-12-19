import SwiftUI

struct PracticeHUD: View {
    @ObservedObject var controller: ScanController

    var body: some View {
        ZStack {
            VStack {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Prova di tiro").font(.headline)
                        Text("Punti \(controller.practice.score) · Colpi \(controller.practice.shots) · A segno \(controller.practice.hits)")
                            .font(.caption.monospacedDigit())
                        Text("Energia \(controller.practice.playerEnergy)% · Scout \(controller.practice.droneEnergy)%")
                            .font(.caption.monospacedDigit())
                        Text(controller.practice.droneState).font(.caption.weight(.medium)).foregroundStyle(.cyan)
                        Text(controller.snapshot.tracking).font(.caption)
                            .foregroundStyle(controller.snapshot.isTrackingNormal ? .green : .orange)
                    }
                    Spacer()
                    Button(controller.practice.paused ? "Riprendi" : "Pausa") {
                        controller.setPracticePaused(!controller.practice.paused)
                    }
                    .disabled(controller.practice.paused && (controller.practice.playerEnergy == 0 || !controller.snapshot.isReady))
                    Button("Termina", role: .destructive) { controller.stopPractice() }
                }.padding(12).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
                Spacer()
                VStack(spacing: 10) {
                    Text(controller.practice.message).font(.subheadline).multilineTextAlignment(.center)
                    Button(action: controller.fire) {
                        Label("Spara", systemImage: "scope").font(.headline).padding(.horizontal, 26).padding(.vertical, 12)
                    }.buttonStyle(.borderedProminent).tint(.cyan).foregroundStyle(.black)
                        .disabled(!controller.practice.canFire)
                }.padding(12).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
            }.padding()
        }
    }
}
