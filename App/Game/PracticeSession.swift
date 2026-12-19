import ARKit
import RealityKit
import Foundation
import simd
import VectorARCore

struct PracticeSnapshot: Equatable {
    var active = false
    var paused = false
    var canFire = false
    var hasTarget = false
    var score = 0
    var shots = 0
    var hits = 0
    var message = "Avvia la prova dopo una scansione completa."
}

/// Owns the visual target and the authoritative game position. All movement and
/// hit validation query the latest reconstruction on its serial queue.
@MainActor
final class PracticeSession {
    private let targetRadius: Float = 0.20
    private let safetyMargin: Float = 0.06
    private let onChange: @MainActor (PracticeSnapshot) -> Void
    private var state = PracticeSnapshot()
    private weak var view: ARView?
    private var worker: ScanSessionDelegate?
    private var loop: Task<Void, Never>?
    private var anchor: AnchorEntity?
    private var model: Entity?
    private var center: SIMD3<Float>?
    private var spawnCenter: SIMD3<Float>?
    private var lateralDirection = SIMD3<Float>(1, 0, 0)
    private var patrolPhase: Float = 0
    private var epoch = 0
    private var nextSpawnTime = 0.0
    private var shotInFlight = false

    init(onChange: @escaping @MainActor (PracticeSnapshot) -> Void) {
        self.onChange = onChange
    }

    func start(view: ARView, worker: ScanSessionDelegate) {
        stop()
        self.view = view
        self.worker = worker
        state = PracticeSnapshot(active: true, message: "Cerco spazio libero verificato per il drone.")
        nextSpawnTime = 0
        publish()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                guard self != nil else { return }
                await self?.tick()
                try? await Task.sleep(for: .milliseconds(90))
            }
        }
    }

    func stop() {
        epoch += 1
        loop?.cancel()
        loop = nil
        removeTarget()
        view = nil
        worker = nil
        shotInFlight = false
        state = PracticeSnapshot()
        publish()
    }

    func setPaused(_ paused: Bool, safeToResume: Bool = false) {
        guard state.active else { return }
        if paused {
            guard !state.paused else { return }
            suspend(message: "Prova in pausa.")
        } else if safeToResume {
            state.paused = false
            state.message = "Cerco spazio libero verificato per il drone."
            nextSpawnTime = 0
            publish()
        }
    }

    func pauseForUnsafeTracking() {
        guard state.active, !state.paused else { return }
        suspend(message: "Tracking o confini non sicuri. Fermati e riprendi quando l’ambiente è stabile.")
    }

    private func suspend(message: String) {
        epoch += 1
        shotInFlight = false
        removeTarget()
        state.paused = true
        state.message = message
        publish()
    }

    func fire() {
        guard state.active, !state.paused, !shotInFlight, let center, let worker,
              let view, let frame = view.session.currentFrame, case .normal = frame.camera.trackingState,
              let ray = view.ray(through: CGPoint(x: view.bounds.midX, y: view.bounds.midY)) else { return }
        shotInFlight = true
        state.shots += 1
        publish()
        let currentEpoch = epoch
        Task { [weak self] in
            let result = await worker.evaluateShot(origin: ray.origin, direction: ray.direction, center: center, radius: self?.targetRadius ?? 0.20)
            guard let self, self.epoch == currentEpoch, self.state.active, !self.state.paused,
                  self.center == center else { return }
            self.shotInFlight = false
            switch result {
            case .hit:
                self.state.hits += 1
                self.state.score += 100
                self.state.message = "Bersaglio colpito!"
                self.removeTarget()
                self.nextSpawnTime = ProcessInfo.processInfo.systemUptime + 0.65
            case .blocked:
                self.state.message = "Colpo bloccato da una superficie o da spazio non verificato."
            case .miss:
                self.state.message = "Colpo mancato."
            }
            self.publish()
        }
    }

    private func tick() async {
        guard state.active, !state.paused, !shotInFlight, let view, let worker,
              let frame = view.session.currentFrame else { return }
        guard case .normal = frame.camera.trackingState else {
            pauseForUnsafeTracking()
            return
        }
        let t = frame.camera.transform
        let camera = SIMD3(t.columns.3.x, t.columns.3.y, t.columns.3.z)
        let forward = -SIMD3(t.columns.2.x, t.columns.2.y, t.columns.2.z)
        let currentEpoch = epoch

        guard let current = center, let origin = spawnCenter else {
            guard ProcessInfo.processInfo.systemUptime >= nextSpawnTime else { return }
            nextSpawnTime = ProcessInfo.processInfo.systemUptime + 0.65
            let position = await worker.findTarget(camera: camera, forward: forward, radius: targetRadius, margin: safetyMargin)
            guard epoch == currentEpoch, state.active, !state.paused, !shotInFlight, !Task.isCancelled else { return }
            guard let position else {
                state.message = "Nessun volume libero verificato. Esplora altre aree in sicurezza."
                publish()
                return
            }
            installTarget(at: position, camera: camera, forward: forward, view: view)
            return
        }

        if simd_distance(camera, current) < 0.8 {
            removeTarget()
            state.message = "Bersaglio troppo vicino. Cerca uno spazio libero."
            publish()
            return
        }

        // Validate the current target too: a new mesh or depth observation may
        // render its previously free volume unusable.
        let stillValid = await worker.canMoveTarget(from: current, to: current, radius: targetRadius, margin: safetyMargin)
        guard epoch == currentEpoch, center == current, state.active, !state.paused, !shotInFlight, !Task.isCancelled else { return }
        guard stillValid else {
            removeTarget()
            state.message = "Lo spazio del drone non è più libero. Cerco un nuovo punto."
            publish()
            return
        }

        let nextPhase = patrolPhase + 0.12
        let position = origin + lateralDirection * (sin(nextPhase) * 0.32)
        let canMove = await worker.canMoveTarget(from: current, to: position, radius: targetRadius, margin: safetyMargin)
        guard epoch == currentEpoch, center == current, state.active, !state.paused, !shotInFlight, !Task.isCancelled else { return }
        patrolPhase = nextPhase
        if canMove && simd_distance(camera, position) >= 0.8 {
            center = position
            model?.look(at: camera, from: position, relativeTo: nil)
        } else {
            model?.look(at: camera, from: current, relativeTo: nil)
        }
    }

    private func installTarget(at position: SIMD3<Float>, camera: SIMD3<Float>, forward: SIMD3<Float>, view: ARView) {
        let anchor = AnchorEntity(world: SIMD3<Float>.zero)
        let drone = DroneVisual.makeScout()
        anchor.addChild(drone)
        view.scene.addAnchor(anchor)
        drone.look(at: camera, from: position, relativeTo: nil)
        self.anchor = anchor
        model = drone
        center = position
        spawnCenter = position
        let horizontal = SIMD3<Float>(forward.x, 0, forward.z)
        if simd_length_squared(horizontal) > 0.04 {
            let normalized = simd_normalize(horizontal)
            lateralDirection = SIMD3(-normalized.z, 0, normalized.x)
        }
        patrolPhase = 0
        state.message = "Inquadra il drone e premi Fuoco."
        publish()
    }

    private func removeTarget() {
        anchor?.removeFromParent()
        anchor = nil
        model = nil
        center = nil
        spawnCenter = nil
    }

    private func publish() {
        state.hasTarget = center != nil
        state.canFire = state.active && !state.paused && state.hasTarget && !shotInFlight
        onChange(state)
    }
}
