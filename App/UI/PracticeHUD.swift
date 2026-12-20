import SwiftUI

struct PracticeHUD: View {
    @ObservedObject var controller: ScanController
    @State private var pressing = false

    var body: some View {
        VStack {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(controller.practice.isSurvival ? "Sopravvivenza · Ondata \(controller.practice.wave)" : controller.practice.modeName).font(.headline)
                    Text("Punti \(controller.practice.score) · Droni \(controller.practice.activeDrones) · Eliminati \(controller.practice.kills)")
                    Text("Precisione \(Int(controller.practice.accuracy * 100))% · Combo \(controller.practice.combo)")
                    if let seconds = controller.practice.remainingTime { Text("Tempo \(Int(max(0, seconds))) s") }
                    Text("Energia giocatore \(controller.practice.playerEnergy)% · Scudo \(Int(controller.practice.shield))%")
                    Text("\(controller.practice.weaponName) · Energia \(Int(controller.practice.weaponEnergy))% · Calore \(Int(controller.practice.heat))%")
                    if controller.practice.overheated { Text("Blaster surriscaldato").foregroundStyle(.orange) }
                    if controller.practice.reloadRemaining > 0 { Text("Ricarica in corso").foregroundStyle(.cyan) }
                    Text(controller.snapshot.tracking).foregroundStyle(controller.snapshot.isTrackingNormal ? .green : .orange)
                }.font(.caption.monospacedDigit())
                Spacer()
                Button(controller.practice.paused ? "Riprendi" : "Pausa") { controller.setPracticePaused(!controller.practice.paused) }
                    .disabled(controller.practice.finished || (controller.practice.paused && !controller.snapshot.isReady))
                Button("Termina", role: .destructive) { controller.stopPractice() }
            }.padding(12).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
            Spacer()
            VStack(spacing: 8) {
                Text(controller.practice.message).font(.subheadline).multilineTextAlignment(.center)
                if controller.practice.charging { ProgressView(value: controller.practice.chargeProgress).tint(.cyan).accessibilityLabel("Carica") }
                HStack {
                    Button("Ricarica") { controller.reloadWeapon() }.disabled(controller.practice.finished || controller.practice.paused || controller.practice.reloadRemaining > 0)
                    if let bonus = controller.practice.bonusName {
                        Button(bonus) { controller.activateBonus() }.disabled(!controller.practice.canUseBonus)
                    }
                    Text("Spara").font(.headline).padding(.horizontal, 26).padding(.vertical, 12)
                        .background(controller.practice.canFire ? Color.cyan : Color.gray, in: Capsule()).foregroundStyle(.black)
                        .contentShape(Capsule())
                        .gesture(DragGesture(minimumDistance: 0).onChanged { _ in
                            if !pressing && controller.practice.canFire { pressing = true; controller.beginFire() }
                        }.onEnded { _ in
                            if pressing { pressing = false; controller.endFire() }
                        })
                        .accessibilityAddTraits(.isButton)
                        .accessibilityAction { controller.fire() }
                }
            }.padding(12).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
        }.padding()
            .onChange(of: controller.practice.paused) { _, paused in if paused { pressing = false } }
            .onChange(of: controller.practice.finished) { _, finished in if finished { pressing = false } }
    }
}
