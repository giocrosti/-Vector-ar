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
                Image(systemName: "plus.circle")
                    .font(.system(size: 34, weight: .ultraLight)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea().allowsHitTesting(false).accessibilityHidden(true)
                PracticeHUD(controller: controller)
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
        .navigationTitle("Scansione LiDAR").navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showControls) { ScanControls(controller: controller) }
        .sheet(isPresented: $showDiagnostics) { ScanDiagnostics(controller: controller) }
        .onDisappear { controller.stopPractice(); controller.pause() }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                if controller.practice.active { controller.setPracticePaused(true) }
                controller.pause()
            }
            else if !paused { controller.resume() }
        }
    }
}

private extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double { min(max(self, range.lowerBound), range.upperBound) }
}
