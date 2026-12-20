import SwiftUI

struct PracticeHUD: View {
    @ObservedObject var controller: ScanController
    var showDiagnostics: () -> Void
    @ObservedObject private var preferences = GamePreferences.shared
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @State private var pressing = false
    @State private var aiming = false

    private var match: PracticeSnapshot { controller.practice }

    var body: some View {
        ZStack(alignment: .bottom) {
            GeometryReader { geometry in
                if let bearing = match.targetBearing, abs(bearing) > 0.48, !match.paused {
                    Image(systemName: "arrowtriangle.up.fill")
                        .foregroundStyle(.red).shadow(color: .black, radius: 2)
                        .rotationEffect(.radians(bearing))
                        .position(x: geometry.size.width * (0.5 + 0.33 * CGFloat(sin(bearing))),
                                  y: geometry.size.height * (0.5 - 0.29 * CGFloat(cos(bearing))))
                        .accessibilityLabel("Direzione del drone")
                }
            }.allowsHitTesting(false)
            if preferences.tapToFire && !match.paused && !match.finished {
                GeometryReader { geometry in
                    Color.clear.frame(width: geometry.size.width / 2)
                        .contentShape(Rectangle())
                        .gesture(DragGesture(minimumDistance: 0).onChanged { _ in
                            if !pressing { pressing = true; controller.beginFire() }
                        }.onEnded { _ in stopFiring() })
                        .offset(x: geometry.size.width / 2)
                }
            }
            HStack {
                verticalVitals
                Spacer()
                ammunition
            }
            .padding(.horizontal, 4)
            .frame(maxHeight: .infinity, alignment: .center)
            .offset(y: -24)
            .allowsHitTesting(false)
            VStack(spacing: 10) {
                header
                Spacer(minLength: 20)
                if match.finished { resultPanel }
                else { bottomControls }
            }
        }
        .padding(12)
        .foregroundStyle(.white)
        .overlay {
            if !match.finished && !match.paused {
                DamageIndicator(match: match, reduced: preferences.reduceEffects || systemReduceMotion)
                    .ignoresSafeArea().allowsHitTesting(false)
            }
        }
        .onChange(of: aiming) { _, value in controller.aiming = value }
        .onChange(of: match.paused) { _, paused in if paused { stopFiring(); aiming = false } }
        .onChange(of: match.finished) { _, finished in if finished { stopFiring(); aiming = false } }
        .onDisappear { stopFiring(); aiming = false; controller.aiming = false }
    }

    private var header: some View {
        HStack {
            Button { controller.setPracticePaused(!match.paused) } label: {
                Image(systemName: match.paused ? "play.fill" : "pause.fill").frame(width: 44, height: 44)
            }.accessibilityLabel(match.paused ? "Riprendi" : "Pausa")
                .disabled(match.finished || (match.paused && !controller.snapshot.isTrackingNormal))
            Spacer()
            VStack(spacing: 4) {
                HStack {
                    Text(match.isSurvival ? "ONDATA \(match.wave)" : match.modeName.uppercased())
                    if let time = match.remainingTime { Text(timeLabel(time)) }
                    Text("\(match.score) PT")
                    if match.combo > 1 { Text("×\(match.combo)").foregroundStyle(.cyan) }
                }.font(.caption.monospaced().bold()).padding(7).background(.black.opacity(0.52), in: Capsule())
                if match.paused {
                    Text(match.message)
                } else if match.boundaryWarning {
                    Text("Limite arena · Rientra al centro").foregroundStyle(.orange)
                } else if match.attackWarning {
                    Label(match.incomingShots > 0 ? "IN ARRIVO" : "ATTACCO", systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                } else if !match.hasTarget && !match.finished {
                    Text("Inquadra uno spazio libero")
                }
            }.font(.caption.bold()).multilineTextAlignment(.center)
            Spacer()
            if match.paused {
                Button(action: showDiagnostics) { Image(systemName: "waveform.path.ecg").frame(width: 44, height: 44) }
                    .accessibilityLabel("Diagnostica")
            }
            Button { controller.stopPractice() } label: {
                Image(systemName: "xmark").frame(width: 44, height: 44)
            }.accessibilityLabel("Termina partita")
        }.foregroundStyle(.white).shadow(color: .black, radius: 3)
    }

    private var bottomControls: some View {
        VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: 12) {
                if preferences.leftHanded { weaponControls }
                else { aimControls }
                Spacer(minLength: 10)
                if preferences.leftHanded { aimControls }
                else { weaponControls }
            }
        }
    }

    private var verticalVitals: some View {
        VStack(spacing: 5) {
            if match.shield > 0 { Text("◆ \(Int(match.shield))").font(.caption2.bold()).foregroundStyle(.cyan) }
            Text("VITA").font(.caption2.bold())
            ForEach(0..<10, id: \.self) { index in
                Rectangle().fill(Double(9 - index) * 10 < Double(match.playerEnergy) ? Color.green : Color.white.opacity(0.15))
                    .frame(width: 8, height: 7)
            }
            Text("\(Int(match.playerEnergy))").font(.caption2.monospacedDigit())
        }.shadow(color: .black, radius: 3)
    }

    private var ammunition: some View {
        VStack(spacing: 5) {
            Text("\(match.ammo)/\(match.magazineCapacity)").font(.headline.monospacedDigit())
            if match.reloadRemaining > 0 {
                ProgressView(value: match.reloadProgress).frame(width: 58).tint(.cyan)
                Text("RICARICA").font(.caption2.bold())
            } else if match.overheated {
                Text("CALORE").foregroundStyle(.orange).font(.caption2.bold())
            }
            ForEach(0..<10, id: \.self) { index in
                Rectangle().fill(Double(9 - index) / 10 < Double(match.ammo) / Double(max(1, match.magazineCapacity)) ? (match.ammo <= max(1, match.magazineCapacity / 4) ? Color.orange : Color.cyan) : Color.white.opacity(0.15))
                    .frame(width: 8, height: 7)
            }
            if match.reloadRemaining == 0 && match.ammo <= max(1, match.magazineCapacity / 4) { Text("POCHI COLPI").font(.caption2.bold()).foregroundStyle(.orange) }
        }.shadow(color: .black, radius: 3)
    }

    private var aimControls: some View {
        VStack {
            if match.canUseBonus { abilities }
            Text("MIRA").font(.caption.bold()).frame(width: 80, height: 80)
                .background(.black.opacity(aiming ? 0.6 : 0.3), in: Circle())
                .overlay(Circle().stroke(.white.opacity(0.6)))
                .contentShape(Circle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { _ in if !match.paused { aiming = true } }.onEnded { _ in aiming = false })
                .accessibilityLabel("Mira")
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
            }.frame(width: 60, height: 60)
        }.buttonStyle(.plain).background(.black.opacity(0.4), in: Circle())
            .disabled(match.paused || match.reloadRemaining > 0)
    }

    private func stopFiring() {
        if pressing { pressing = false; controller.endFire() }
    }
    private var fireControl: some View {
        VStack(spacing: 3) {
            Image(systemName: "scope").font(.title2.weight(.medium))
            Text("FUOCO").font(.caption2.weight(.heavy))
        }
        .frame(width: 96, height: 96)
        .foregroundStyle(.white)
        .background((match.canFire ? Color.cyan : Color.gray).opacity(0.35), in: Circle())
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
            Button(controller.snapshot.quickPlay ? "Termina partita" : "Torna alla scansione") { controller.stopPractice() }
                .buttonStyle(.borderedProminent).tint(.cyan).foregroundStyle(.black)
        }.padding(20).frame(maxWidth: .infinity).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18))
    }

    private func timeLabel(_ time: Double) -> String {
        let seconds = Int(max(0, time))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

private struct DamageIndicator: View {
    let match: PracticeSnapshot
    let reduced: Bool

    var body: some View {
        let critical = match.playerEnergy < 30
        let pulse = reduced ? 0.2 : 0.22 + 0.12 * sin(Double(match.elapsed) * 7.5)
        let alpha = max(critical ? pulse : 0, match.damageIntensity)
        if alpha > 0 {
            GeometryReader { geo in
                let size = geo.size
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                EllipticalGradient(colors: [.clear, .red.opacity(alpha)], center: .center,
                                   startRadiusFraction: 0.29, endRadiusFraction: 0.56)
                if match.damageIntensity > 0 {
                    Path { path in
                        for step in -12...12 {
                            let angle = match.damageBearing + Double(step) * 0.027
                            let point = CGPoint(x: center.x + size.width * 0.47 * CGFloat(sin(angle)),
                                                y: center.y - size.height * 0.46 * CGFloat(cos(angle)))
                            if step == -12 { path.move(to: point) } else { path.addLine(to: point) }
                        }
                    }.stroke(.red, style: StrokeStyle(lineWidth: 7, lineCap: .round))
                        .shadow(color: .red, radius: 5)
                }
            }
        }
    }
}
