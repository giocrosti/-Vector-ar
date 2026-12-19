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
    var playerEnergy = 100
    var droneEnergy = 100
    var droneState = "Generazione"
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
    private var autonomy = DroneAutonomy()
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
        } else if safeToResume && state.playerEnergy > 0 {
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
                if self.autonomy.receiveHit() {
                    self.state.score += 25
                    self.state.droneEnergy = Int((self.autonomy.health * 100).rounded())
                    self.state.message = "Scout danneggiato. Cerca un nuovo angolo di tiro."
                } else {
                    self.state.score += 100
                    self.state.droneEnergy = 0
                    self.state.droneState = "Distrutto"
                    self.state.message = "Scout eliminato!"
                    self.removeTarget()
                    self.nextSpawnTime = ProcessInfo.processInfo.systemUptime + 0.8
                }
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

        guard let current = center else {
            guard ProcessInfo.processInfo.systemUptime >= nextSpawnTime else { return }
            nextSpawnTime = ProcessInfo.processInfo.systemUptime + 0.65
            let position = await worker.findTarget(camera: camera, forward: forward, radius: targetRadius, margin: safetyMargin)
            guard epoch == currentEpoch, state.active, !state.paused, !shotInFlight, !Task.isCancelled else { return }
            guard let position else {
                state.message = "Nessun volume libero verificato. Esplora altre aree in sicurezza."
                publish()
                return
            }
            installTarget(at: position, camera: camera, view: view)
            return
        }

        let playerDistance = simd_distance(camera, current)
        if playerDistance < 0.65 {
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

        let line = await worker.evaluateShot(origin: current, direction: camera - current, center: camera, radius: 0.15)
        guard epoch == currentEpoch, center == current, state.active, !state.paused, !shotInFlight, !Task.isCancelled else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let (decision, delta) = autonomy.update(now: now, distance: playerDistance, lineOfSight: line == .hit)
        autonomy.replanIfPlayerMoved(camera)
        let label = stateLabel(decision.state)
        if state.droneState != label {
            state.droneState = label
            publish()
        }

        if decision.wantsFire && line == .hit {
            state.playerEnergy = max(0, state.playerEnergy - 10)
            state.message = "Colpo dello Scout! Riparati dietro una copertura reale."
            if state.playerEnergy == 0 {
                suspend(message: "Energia esaurita. Termina la prova per ricominciare.")
                return
            }
            publish()
        }

        let navigating = [.patrol, .search, .reposition, .evade, .engage, .reload].contains(decision.state)
        if navigating && (decision.wantsPath || autonomy.route.isEmpty) && now >= autonomy.nextPlanTime {
            autonomy.nextPlanTime = now + 0.9
            let path = await worker.planTargetPath(from: current, player: camera, state: decision.state,
                                                   radius: targetRadius, margin: safetyMargin)
            guard epoch == currentEpoch, center == current, state.active, !state.paused, !shotInFlight, !Task.isCancelled else { return }
            if let path { autonomy.setRoute(path, player: camera) }
        }

        guard let position = autonomy.propose(from: current, speed: decision.speed, deltaTime: delta,
                                              radius: targetRadius + safetyMargin, otherDrones: []) else {
            orientTarget(at: current, toward: camera, previous: current, deltaTime: delta)
            return
        }
        let canMove = await worker.canMoveTarget(from: current, to: position, radius: targetRadius, margin: safetyMargin)
        guard epoch == currentEpoch, center == current, state.active, !state.paused, !shotInFlight, !Task.isCancelled else { return }
        // Moving closer is disallowed at short range; an evading drone may retreat.
        let validSeparation = simd_distance(camera, position) >= 0.8 || simd_distance(camera, position) > playerDistance
        if canMove && validSeparation {
            center = position
            orientTarget(at: position, toward: camera, previous: current, deltaTime: delta)
        } else {
            autonomy.clearRoute()
            orientTarget(at: current, toward: camera, previous: current, deltaTime: delta)
        }
    }

    private func installTarget(at position: SIMD3<Float>, camera: SIMD3<Float>, view: ARView) {
        let anchor = AnchorEntity(world: SIMD3<Float>.zero)
        let drone = DroneVisual.makeScout()
        anchor.addChild(drone)
        view.scene.addAnchor(anchor)
        self.anchor = anchor
        model = drone
        center = position
        autonomy = DroneAutonomy()
        orientTarget(at: position, toward: camera, previous: position, deltaTime: 1)
        state.droneEnergy = 100
        state.droneState = "Generazione"
        state.message = "Inquadra il drone autonomo e premi Spara."
        publish()
    }

    private func removeTarget() {
        anchor?.removeFromParent()
        anchor = nil
        model = nil
        center = nil
        autonomy = DroneAutonomy()
    }

    private func orientTarget(at position: SIMD3<Float>, toward camera: SIMD3<Float>, previous: SIMD3<Float>, deltaTime: Float) {
        guard let model else { return }
        model.setPosition(position, relativeTo: nil)
        let facing = SIMD3<Float>(camera.x - position.x, 0, camera.z - position.z)
        guard simd_length_squared(facing) > 0.001 else { return }
        let axis = simd_normalize(facing)
        let yaw = atan2(-axis.x, -axis.z)
        let sideways = SIMD3<Float>(-axis.z, 0, axis.x)
        let travel = simd_dot(position - previous, sideways) / max(0.02, deltaTime)
        let roll = max(-0.2, min(0.2, travel * 0.25))
        let desired = simd_quatf(angle: yaw, axis: SIMD3(0, 1, 0)) * simd_quatf(angle: roll, axis: SIMD3(0, 0, 1))
        model.orientation = simd_slerp(model.orientation, desired, min(1, deltaTime * 6))
    }

    private func stateLabel(_ state: DroneState) -> String {
        switch state {
        case .spawn: "Generazione"
        case .patrol: "Pattuglia"
        case .search: "Ricerca"
        case .engage: "Attacco"
        case .evade: "Evasione"
        case .reposition: "Riposizionamento"
        case .reload: "Ricarica"
        case .damaged: "Danneggiato"
        case .destroyed: "Distrutto"
        }
    }

    private func publish() {
        state.hasTarget = center != nil
        state.canFire = state.active && !state.paused && state.hasTarget && !shotInFlight
        onChange(state)
    }
}
