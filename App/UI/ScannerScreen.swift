import SwiftUI
import VectorARCore

struct ScannerScreen: View {
    let configuration: MatchConfiguration
    @StateObject private var controller = ScanController()
    @State private var showControls = false
    @State private var showDiagnostics = false
    @State private var paused = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ZStack(alignment: .bottom) {
            ScanCameraView(controller: controller).ignoresSafeArea()
            if controller.practice.active {
                if !controller.practice.finished {
                    WeaponFeedback(match: controller.practice)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                        .allowsHitTesting(false).accessibilityHidden(true)
                    ReticleView(match: controller.practice)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
                }
                PracticeHUD(controller: controller) {
                    if !controller.practice.paused && !controller.practice.finished { controller.setPracticePaused(true) }
                    showDiagnostics = true
                }
            } else {
            VStack(spacing: 10) {
                HStack {
                    Label(controller.snapshot.tracking, systemImage: controller.snapshot.isTrackingNormal ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(controller.snapshot.isTrackingNormal ? .green : .orange)
                    Spacer()
                    Button { showDiagnostics = true } label: { Image(systemName: "waveform.path.ecg") }.accessibilityLabel("Diagnostica")
                    Button { showControls = true } label: { Image(systemName: "slider.horizontal.3") }.accessibilityLabel("Controlli scansione")
                }.font(.subheadline.weight(.semibold))
                Text(controller.snapshot.instruction).font(.subheadline).frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityIdentifier("scanner.instruction")
                if controller.snapshot.boundaryWarning {
                    Label("Vicino al limite dell’arena. Fermati e controlla lo spazio.", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.semibold)).foregroundStyle(.orange)
                }
                HStack {
                    Text("Copertura \(Int((controller.snapshot.coverage * 100).clamped(to: 0...100)))%")
                    Spacer()
                    Text("Volume libero \(controller.snapshot.freeVolume, specifier: "%.1f") m³")
                }.font(.caption.monospacedDigit())
                ProgressView(value: controller.snapshot.coverage.clamped(to: 0...1))
                    .tint(.cyan).accessibilityLabel("Copertura osservata dell’arena")
                if !controller.snapshot.surfaces.isEmpty {
                    Text(controller.snapshot.surfaces.joined(separator: " · "))
                        .font(.caption).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack {
                    Button(paused ? "Riprendi" : "Pausa", systemImage: paused ? "play.fill" : "pause.fill") {
                        paused.toggle()
                        if paused { controller.pause() } else { controller.resume() }
                    }
                    Spacer()
                    Text(paused ? "In pausa" : controller.snapshot.isReady ? "Ambiente pronto" : "Scansione in corso")
                        .font(.caption.weight(.medium))
                }
                if controller.snapshot.isReady && !paused {
                    Button("Avvia partita", systemImage: "scope") { controller.startPractice(config: configuration) }
                        .buttonStyle(.borderedProminent).tint(.cyan).foregroundStyle(.black)
                }
            }.padding(16).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 18)).padding()
            }
        }
        .overlay(alignment: .leading) { DebugStatusOverlay(controller: controller).padding(.leading, 8) }
        .navigationTitle("Scansione LiDAR").navigationBarTitleDisplayMode(.inline)
        .toolbar(controller.practice.active ? .hidden : .visible, for: .navigationBar)
        .sheet(isPresented: $showControls) { ScanControls(controller: controller) }
        .sheet(isPresented: $showDiagnostics) { ScanDiagnostics(controller: controller) }
        .onAppear { OrientationPolicy.set(.landscape) }
        .onDisappear { controller.stopPractice(); controller.pause(); OrientationPolicy.set(.allButUpsideDown) }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                if controller.practice.active { controller.setPracticePaused(true) }
                controller.pause()
            }
            else if !paused { controller.resume() }
        }
    }
}

private struct ReticleView: View {
    let match: PracticeSnapshot
    @State private var flash = false

    var body: some View {
        ZStack {
            if flash {
                Circle().stroke(.cyan.opacity(0.9), lineWidth: 3).frame(width: 56, height: 56)
            }
            Circle().stroke(Color.white.opacity(0.7), lineWidth: 1.2).frame(width: 32, height: 32)
            Circle().fill(match.canFire ? Color.cyan : Color.white).frame(width: 4, height: 4)
            ForEach(0..<4) { index in
                Capsule().fill(match.canFire ? Color.cyan : Color.white.opacity(0.65))
                    .frame(width: 2, height: 8).offset(y: -24).rotationEffect(.degrees(Double(index) * 90))
            }
            if match.charging {
                Circle().trim(from: 0, to: match.chargeProgress)
                    .stroke(Color.cyan, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .rotationEffect(.degrees(-90)).frame(width: 43, height: 43)
            }
        }.frame(width: 60, height: 60)
            .task(id: match.shotSequence) {
                guard match.shotSequence > 0 else { return }
                flash = true
                try? await Task.sleep(for: .milliseconds(130))
                if !Task.isCancelled { flash = false }
            }
    }
}

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double { min(max(self, range.lowerBound), range.upperBound) }
}
