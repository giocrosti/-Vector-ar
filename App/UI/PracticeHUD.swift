import SwiftUI

struct PracticeHUD: View {
    @ObservedObject var controller: ScanController
    var showDiagnostics: () -> Void
    @ObservedObject private var preferences = GamePreferences.shared
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @State private var pressing = false
    @State private var damageBorder = false
    @State private var damageTask: Task<Void, Never>?

    private var match: PracticeSnapshot { controller.practice }

    var body: some View {
        VStack(spacing: 10) {
            header
            vitals
            Spacer(minLength: 20)
            if match.finished { resultPanel }
            else { bottomControls }
        }
        .padding(12)
        .overlay {
            if damageBorder {
                RoundedRectangle(cornerRadius: 16).stroke(Color.red.opacity(0.65), lineWidth: 3)
                    .ignoresSafeArea().allowsHitTesting(false)
            }
        }
        .onChange(of: match.paused) { _, paused in if paused { stopFiring() } }
        .onChange(of: match.finished) { _, finished in if finished { stopFiring() } }
        .onChange(of: match.playerEnergy) { previous, current in
            guard current < previous, !preferences.reduceEffects, !systemReduceMotion else { return }
            damageTask?.cancel()
            damageBorder = true
            damageTask = Task {
                try? await Task.sleep(for: .milliseconds(200))
                if !Task.isCancelled { withAnimation(.easeOut(duration: 0.18)) { damageBorder = false } }
            }
        }
        .onDisappear { stopFiring(); damageTask?.cancel() }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(match.isSurvival ? "ONDATA \(match.wave)" : match.modeName.uppercased())
                    .font(.caption.monospaced().weight(.semibold)).foregroundStyle(.cyan)
                Text("\(match.score)").font(.system(.title2, design: .monospaced, weight: .bold))
                    .contentTransition(.numericText())
                Text("\(match.kills) eliminati · \(match.activeDrones) attivi").font(.caption2).foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            VStack(spacing: 4) {
                if let time = match.remainingTime {
                    Text(timeLabel(time)).font(.system(.headline, design: .monospaced)).foregroundStyle(time < 10 ? .orange : .white)
                } else { Text(timeLabel(Double(match.elapsed))).font(.caption.monospacedDigit()) }
                if let bearing = match.targetBearing, !match.paused {
                    Image(systemName: "location.north.fill")
                        .rotationEffect(.radians(bearing)).foregroundStyle(.cyan)
                        .accessibilityLabel("Direzione del drone più vicino")
                }
                Label(controller.snapshot.tracking, systemImage: controller.snapshot.isTrackingNormal ? "checkmark.circle" : "exclamationmark.triangle")
                    .foregroundStyle(controller.snapshot.isTrackingNormal ? .green : .orange).font(.caption2)
            }
            Spacer(minLength: 4)
            HStack(spacing: 9) {
                Button(action: showDiagnostics) { Image(systemName: "waveform.path.ecg").frame(width: 40, height: 40) }
                    .buttonStyle(.bordered).accessibilityLabel("Diagnostica")
                Button { controller.setPracticePaused(!match.paused) } label: {
                    Image(systemName: match.paused ? "play.fill" : "pause.fill").frame(width: 40, height: 40)
                }.buttonStyle(.bordered).tint(.cyan)
                    .accessibilityLabel(match.paused ? "Riprendi" : "Pausa")
                    .disabled(match.finished || (match.paused && !controller.snapshot.isReady))
                Button(role: .destructive) { controller.stopPractice() } label: {
                    Image(systemName: "xmark").frame(width: 36, height: 40)
                }.buttonStyle(.bordered).accessibilityLabel("Termina partita")
            }
        }.padding(11).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }

    private var vitals: some View {
        HStack(spacing: 12) {
            meter("Energia", value: Float(match.playerEnergy), color: match.playerEnergy < 25 ? .red : .green)
            meter("Scudo", value: match.shield, color: .cyan)
            meter(match.weaponName, value: match.weaponEnergy, color: .cyan)
            meter("Calore", value: match.heat, color: .orange)
        }.padding(10).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func meter(_ label: String, value: Float, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.caption2).lineLimit(1)
            ProgressView(value: Double(min(100, max(0, value))), total: 100).tint(color)
                .accessibilityLabel(label).accessibilityValue("\(Int(value)) percento")
        }.frame(maxWidth: .infinity, alignment: .leading)
    }

    private var bottomControls: some View {
        VStack(spacing: 8) {
            if !match.message.isEmpty {
                Text(match.message).font(.caption.weight(.medium)).multilineTextAlignment(.center)
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(.black.opacity(0.45), in: Capsule())
            }
            HStack(alignment: .bottom, spacing: 12) {
                if preferences.leftHanded { weaponControls }
                else { abilities }
                Spacer(minLength: 10)
                VStack(spacing: 3) {
                    Text("\(match.ammo) / \(match.magazineCapacity)").font(.system(.title2, design: .monospaced, weight: .bold)).foregroundStyle(match.needsReload ? .orange : .white)
                    Text(match.weaponMode.uppercased()).font(.caption2.bold())
                    if match.attackWarning { Label(match.incomingShots > 0 ? "COLPI IN ARRIVO" : "ATTACCO IMMINENTE", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange).font(.caption.bold()) }
                    if match.needsReload && match.reloadRemaining <= 0 { Text("CARICATORE VUOTO").foregroundStyle(.orange).font(.caption.bold()) }
                    if match.reloadRemaining > 0 { ProgressView(value: match.reloadProgress).tint(.cyan); Text("Ricarica \(match.reloadRemaining, specifier: "%.1f") s").font(.caption) }
                    Text("PRECISIONE \(Int(match.accuracy * 100))%").font(.caption2.monospaced().weight(.medium))
                    if match.combo > 1 { Text("COMBO ×\(match.combo)").font(.caption.weight(.bold)).foregroundStyle(.cyan) }
                    if match.charging { ProgressView(value: match.chargeProgress).tint(.cyan).accessibilityLabel("Carica Nova") }
                    if match.overheated { Text("Surriscaldato").font(.caption2).foregroundStyle(.orange) }
                }.padding(8).background(.black.opacity(0.45), in: RoundedRectangle(cornerRadius: 10))
                Spacer(minLength: 10)
                if preferences.leftHanded { abilities }
                else { weaponControls }
            }
        }
    }

    private var abilities: some View {
        VStack(spacing: 8) {
            Button { controller.activateBonus() } label: {
                Label(match.bonusName ?? "Bonus", systemImage: "bolt.shield").font(.caption.weight(.medium))
                    .padding(.horizontal, 8).padding(.vertical, 6)
            }.buttonStyle(.borderedProminent).tint(.black.opacity(0.65)).disabled(!match.canUseBonus)
        }
    }

    private var weaponControls: some View {
        HStack(alignment: .bottom, spacing: 12) {
            if !preferences.leftHanded { reloadControl }
            fireControl
            if preferences.leftHanded { reloadControl }
        }
    }

    private var reloadControl: some View {
        Button { controller.reloadWeapon() } label: {
            VStack(spacing: 3) {
                Image(systemName: "arrow.clockwise").font(.title2.bold())
                Text("RICARICA").font(.caption2.bold())
            }.frame(width: 72, height: 72)
        }.buttonStyle(.borderedProminent).tint(.black.opacity(0.75))
            .disabled(match.paused || match.reloadRemaining > 0)
    }

    private func stopFiring() {
        if pressing { pressing = false; controller.endFire() }
    }
    private var fireControl: some View {
        VStack(spacing: 3) {
            Image(systemName: "scope").font(.title2.weight(.medium))
            Text("SPARA").font(.caption2.weight(.heavy))
        }
        .frame(width: 96, height: 96)
        .foregroundStyle(.black)
        .background(match.canFire ? Color.cyan : Color.gray, in: Circle())
        .overlay(Circle().stroke(.white.opacity(0.7), lineWidth: 2).padding(5))
        .scaleEffect(pressing ? 0.9 : 1)
        .animation(.easeOut(duration: 0.1), value: pressing)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 0).onChanged { _ in
            if !pressing && match.canFire { pressing = true; controller.beginFire() }
        }.onEnded { _ in
            if pressing { pressing = false; controller.endFire() }
        })
        .accessibilityAddTraits(.isButton).accessibilityLabel("Spara").accessibilityAction { controller.fire() }
    }

    private var resultPanel: some View {
        VStack(spacing: 10) {
            Text("Partita conclusa").font(.title2.bold())
            Text("\(match.score) punti").font(.system(.title, design: .monospaced, weight: .bold)).foregroundStyle(.cyan)
            Text("\(match.kills) eliminati · \(Int(match.accuracy * 100))% precisione · Serie \(match.bestStreak)")
                .font(.caption).multilineTextAlignment(.center)
            Button("Torna alla scansione") { controller.stopPractice() }
                .buttonStyle(.borderedProminent).tint(.cyan).foregroundStyle(.black)
        }.padding(20).frame(maxWidth: .infinity).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private func timeLabel(_ time: Double) -> String {
        let seconds = Int(max(0, time))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}
