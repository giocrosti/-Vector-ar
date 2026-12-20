import ARKit
import RealityKit
import Foundation
import simd
import VectorARCore

struct PracticeSnapshot: Equatable {
    var active = false
    var paused = false
    var finished = false
    var canFire = false
    var hasTarget = false
    var score = 0
    var shots = 0
    var hits = 0
    var kills = 0
    var playerEnergy = 100
    var droneEnergy = 100
    var droneState = "Generazione"
    var wave = 1
    var activeDrones = 0
    var remainingTime: Double?
    var weaponEnergy: Float = 100
    var heat: Float = 0
    var shield: Float = 0
    var weaponName = "Pulse"
    var modeName = "Allenamento"
    var isSurvival = false
    var reloadRemaining: Float = 0
    var overheated = false
    var bonusName: String?
    var canUseBonus = false
    var accuracy = 0.0
    var combo = 0
    var bestStreak = 0
    var elapsed: Float = 0
    var charging = false
    var chargeProgress = 0.0
    var message = "Avvia una partita dopo la scansione."
    var targetBearing: Double?
    var debugDrones: [String] = []
    var debugClearances: [String] = []
}

/// Single-player match presentation and integration with the live AR environment.
/// MatchRules alone decides combat statistics, weapon state, waves and victory/end conditions.
@MainActor
final class PracticeSession {
    private let safetyMargin: Float = 0.06
    private let audio = GameAudio()
    private let haptics = GameHaptics()
    private let effects = GameEffects()
    private let preferences = GamePreferences.shared
    private let onChange: @MainActor (PracticeSnapshot) -> Void
    private var state = PracticeSnapshot()
    private var rules = MatchRules(configuration: MatchConfiguration())
    private weak var view: ARView?
    private var worker: ScanSessionDelegate?
    private var loop: Task<Void, Never>?
    private var drones: [Int: ActiveDrone] = [:]
    private var epoch = 0
    private var nextSpawnTime = 0.0
    private var lastTickTime = 0.0
    private var shotInFlight = false
    private var fireHeld = false
    private var accessibilityCharge = false
    private var historyRecorded = false
    private weak var debugRenderer: SceneDebugRenderer?
    private var debugShots: [DebugShotData] = []
    private var lastDebug = -Double.infinity
    private var clearanceInFlight = false
    private var lastDroneLabels: [String] = []
    private var lastClearances: [String] = []
    private var lastDiagnosticReport: GameDiagnosticReport?

    init(onChange: @escaping @MainActor (PracticeSnapshot) -> Void) {
        self.onChange = onChange
    }

    func start(configuration: MatchConfiguration, view: ARView, worker: ScanSessionDelegate, debugRenderer: SceneDebugRenderer) {
        stop()
        self.view = view
        self.worker = worker
        self.debugRenderer = debugRenderer
        debugShots.removeAll(keepingCapacity: true)
        lastDroneLabels.removeAll()
        lastClearances.removeAll()
        lastDebug = -.infinity
        clearanceInFlight = false
        effects.connect(view)
        audio.start()
        rules = MatchRules(configuration: configuration)
        historyRecorded = false
        state = PracticeSnapshot(active: true, message: "Cerco spazio libero verificato per i droni.")
        nextSpawnTime = 0
        lastTickTime = ProcessInfo.processInfo.systemUptime
        publish()
        loop = Task { [weak self] in
            while !Task.isCancelled {
                guard self != nil else { return }
                await self?.tick()
                try? await Task.sleep(for: .seconds(self?.tuning.gameInterval ?? 0.09))
            }
        }
    }

    func stop() {
        if state.active {
            cancelInput()
            if !rules.isFinished { rules.finish() }
            recordResult()
            lastDiagnosticReport = diagnosticReport()
        }
        epoch += 1
        loop?.cancel()
        loop = nil
        removeDrones(requeue: false)
        effects.disconnect()
        debugRenderer?.clearGame()
        audio.stop()
        haptics.stop()
        view = nil
        worker = nil
        state = PracticeSnapshot()
        onChange(state)
    }

    func setPaused(_ paused: Bool, safeToResume: Bool = false) {
        guard state.active, !rules.isFinished else { return }
        if paused {
            guard !state.paused else { return }
            suspend(message: "Partita in pausa.")
        } else if safeToResume {
            state.paused = false
            state.message = "Cerco spazio libero verificato."
            nextSpawnTime = 0
            lastTickTime = ProcessInfo.processInfo.systemUptime
            audio.start()
            publish()
        }
    }

    func pauseForUnsafeTracking() {
        guard state.active, !state.paused, !rules.isFinished else { return }
        suspend(message: "Tracking o confini non sicuri. Fermati e riprendi quando l’ambiente è stabile.")
    }

    private func suspend(message: String) {
        epoch += 1
        cancelInput()
        removeDrones(requeue: true)
        effects.clear()
        debugRenderer?.clearGame()
        clearanceInFlight = false
        audio.pause()
        state.paused = true
        state.message = message
        publish()
    }

    func beginFire() {
        guard state.active, !state.paused, !rules.isFinished, !fireHeld else { return }
        fireHeld = true
        if rules.configuration.weapon == .nova {
            rules.beginCharge()
            publish()
        } else {
            submitShot()
        }
    }

    func endFire() {
        let held = fireHeld
        fireHeld = false
        guard held, rules.configuration.weapon == .nova else { publish(); return }
        if rules.canFire { submitShot() }
        else { rules.cancelCharge(); state.message = "Carica Nova interrotta."; publish() }
    }

    /// Also used by the accessibility action, which can charge Nova without a hold gesture.
    func fire() {
        guard state.active, !state.paused, !rules.isFinished else { return }
        if rules.configuration.weapon == .nova && !rules.canFire {
            guard rules.canBeginCharge else { return }
            accessibilityCharge = true
            rules.beginCharge()
            publish()
        } else {
            submitShot()
        }
    }

    func reloadWeapon() {
        guard state.active, !state.paused, !rules.isFinished else { return }
        fireHeld = false
        accessibilityCharge = false
        rules.cancelCharge()
        let previous = rules.reloadRemaining
        rules.reload()
        if rules.reloadRemaining > previous { feedback(.reload) }
        publish()
    }

    func activateBonus() {
        guard state.active, !state.paused, !rules.isFinished, let bonus = rules.availableBonus else { return }
        if rules.activateBonus() { state.message = "Bonus attivato: \(bonus.label)."; feedback(.bonus) }
        publish()
    }

    private func submitShot() {
        guard state.active, !state.paused, !rules.isFinished, !shotInFlight, let worker,
              let view, let frame = view.session.currentFrame, case .normal = frame.camera.trackingState,
              let ray = view.ray(through: CGPoint(x: view.bounds.midX, y: view.bounds.midY)), rules.fire() else { return }
        let range = rules.configuration.weapon.configuration.range
        let weapon = rules.configuration.weapon
        feedback(.weapon(weapon), at: ray.origin + ray.direction * 0.2)
        let target = drones.values.compactMap { drone -> (id: Int, center: SIMD3<Float>, radius: Float, distance: Float)? in
            guard drone.visible, let distance = ArenaCollision.raySphere(origin: ray.origin, direction: ray.direction,
                center: drone.position, radius: drone.radius, maxDistance: range) else { return nil }
            return (drone.id, drone.position, drone.radius, distance)
        }.min { $0.distance < $1.distance }
        shotInFlight = true
        publish()
        let currentEpoch = epoch
        Task { [weak self] in
            let result: ShotResult
            let visualDistance: Float
            if let target {
                result = await worker.evaluateShot(origin: ray.origin, direction: ray.direction,
                    center: target.center, radius: target.radius, maxDistance: range)
                if result == .hit { visualDistance = target.distance }
                else {
                    visualDistance = await worker.traceVisualDistance(origin: ray.origin, direction: ray.direction,
                        maxDistance: min(range, target.distance))
                }
            } else {
                visualDistance = await worker.traceVisualDistance(origin: ray.origin, direction: ray.direction, maxDistance: range)
                result = visualDistance < range - 0.03 ? .blocked : .miss
            }
            guard let self, self.epoch == currentEpoch, self.state.active, !self.state.paused,
                  !self.rules.isFinished else { return }
            self.shotInFlight = false
            self.effects.beam(origin: ray.origin, direction: ray.direction, distance: visualDistance, weapon: weapon)
            let point = ray.origin + simd_normalize(ray.direction) * visualDistance
            self.noteDebugShot(DebugShotData(start: ray.origin, end: point, result: result,
                hasImpact: visualDistance > 0.19 && result != .miss))
            self.completeShot(result, targetID: target?.id, distance: target?.distance, impact: visualDistance > 0.19 ? point : nil)
        }
    }

    private func completeShot(_ result: ShotResult, targetID: Int?, distance: Float?, impact: SIMD3<Float>?) {
        guard let resolution = rules.resolveShot(result, targetID: targetID, distance: distance) else { publish(); return }
        switch resolution {
        case .hit:
            if let impact { effects.impact(at: impact); feedback(.hit, at: impact) }
            if let targetID, let drone = drones[targetID], let logical = rules.drone(id: targetID) {
                drone.autonomy.updateHealth(logical.health / max(1, logical.maxHealth), wasHit: true)
                state.message = "\(logical.kind.label) colpito!"
            }
        case .destroyed:
            if let targetID, let drone = drones[targetID] {
                effects.impact(at: drone.position, destroyed: true)
                feedback(.destroyed, at: drone.position)
            }
            if let targetID { removeDrone(targetID, requeue: false) }
            nextSpawnTime = ProcessInfo.processInfo.systemUptime + 0.3
            state.message = "Bersaglio eliminato!"
        case .blocked:
            if let impact { effects.impact(at: impact, blocked: true) }
            feedback(.blocked, at: impact)
            state.message = "Colpo bloccato da una superficie o da spazio non verificato."
        case .miss:
            state.message = "Colpo mancato."
        }
        publish()
    }

    private func cancelInput() {
        fireHeld = false
        accessibilityCharge = false
        rules.cancelCharge()
        if shotInFlight { rules.cancelShot() }
        shotInFlight = false
    }

    private func tick() async {
        guard state.active, !state.paused, !rules.isFinished, let view, let worker,
              let frame = view.session.currentFrame else { return }
        guard case .normal = frame.camera.trackingState else { pauseForUnsafeTracking(); return }
        let now = ProcessInfo.processInfo.systemUptime
        rules.update(deltaTime: Float(max(0, now - lastTickTime)))
        lastTickTime = now
        if rules.isFinished { finishMatch(); return }

        if rules.configuration.weapon == .flux && fireHeld && rules.canFire { submitShot() }
        if accessibilityCharge && rules.canFire { accessibilityCharge = false; submitShot() }
        guard !shotInFlight else { publish(); return }

        let t = frame.camera.transform
        audio.updateListener(t)
        let camera = SIMD3(t.columns.3.x, t.columns.3.y, t.columns.3.z)
        let forward = -SIMD3(t.columns.2.x, t.columns.2.y, t.columns.2.z)
        let currentEpoch = epoch
        let limit = min(rules.maxActiveDrones, tuning.maxActiveDrones)
        if drones.count > limit {
            for id in drones.keys.sorted(by: >).prefix(drones.count - limit) { removeDrone(id, requeue: true) }
        }
        if now >= nextSpawnTime, let kind = rules.nextDroneKind, drones.count < limit {
            nextSpawnTime = now + 0.45
            let position = await worker.findTarget(camera: camera, forward: forward, radius: kind.configuration.radius,
                                                   margin: safetyMargin, otherDrones: obstacles(excluding: nil))
            guard canAdvance(epoch: currentEpoch) else { return }
            if let position, rules.nextDroneKind == kind, let logical = rules.spawnDrone() {
                let drone = ActiveDrone(logical: logical, position: position, view: view)
                drones[drone.id] = drone
                drone.orient(toward: camera, previous: position, deltaTime: 1)
                state.message = logical.isBoss ? "Boss Titan nell’arena!" : "\(logical.kind.label) in arrivo."
            } else if drones.isEmpty {
                state.message = "Nessun volume libero verificato. Esplora altre aree in sicurezza."
            }
        }

        for id in drones.keys.sorted() {
            guard let drone = drones[id], canAdvance(epoch: currentEpoch) else { break }
            await updateDrone(drone, camera: camera, worker: worker, epoch: currentEpoch)
            if rules.isFinished { finishMatch(); return }
        }
        if let nearest = drones.values.min(by: { simd_distance(camera, $0.position) < simd_distance(camera, $1.position) }) {
            let right = SIMD3(t.columns.0.x, t.columns.0.y, t.columns.0.z)
            let offset = nearest.position - camera
            state.targetBearing = Double(atan2(simd_dot(offset, right), simd_dot(offset, forward)))
        } else { state.targetBearing = nil }
        refreshGameDebug(now: now, worker: worker, epoch: currentEpoch)
        publish()
    }

    private func updateDrone(_ drone: ActiveDrone, camera: SIMD3<Float>, worker: ScanSessionDelegate, epoch currentEpoch: Int) async {
        guard let logical = rules.drone(id: drone.id) else { removeDrone(drone.id, requeue: false); return }
        let position = drone.position
        let distance = simd_distance(camera, position)
        if distance < 0.65 {
            removeDrone(drone.id, requeue: true)
            state.message = "Drone troppo vicino al giocatore. Cerco un nuovo punto."
            return
        }
        let valid = await worker.canMoveTarget(from: position, to: position, radius: drone.radius, margin: safetyMargin)
        guard canAdvance(epoch: currentEpoch), drones[drone.id] === drone else { return }
        guard valid else { removeDrone(drone.id, requeue: true); return }

        drone.updateVisibility(camouflaged: rules.configuration.mode != .training && rules.isCamouflaged(id: drone.id))
        let detailed = tuning.preferredFPS == 60 && distance < 3.5
        DroneVisual.setDetail(drone.model, enabled: detailed)
        DroneVisual.animate(drone.model, elapsed: rules.stats.elapsed, reduceEffects: effects.reduced || !detailed)
        DroneVisual.setShield(drone.model, active: logical.shield > 0)
        let line = await worker.evaluateShot(origin: position, direction: camera - position, center: camera, radius: 0.15)
        guard canAdvance(epoch: currentEpoch), drones[drone.id] === drone else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let (decision, delta) = drone.autonomy.update(now: now, distance: distance, lineOfSight: line == .hit)
        drone.autonomy.replanIfPlayerMoved(camera)
        if decision.wantsFire && line == .hit && drone.visible && rules.configuration.mode != .training && !rules.attacksDisabled {
            if rules.receiveAttack(from: drone.id) {
                effects.beam(origin: position, direction: camera - position, distance: max(0, distance - 0.15))
                let end = position + simd_normalize(camera - position) * max(0, distance - 0.15)
                noteDebugShot(DebugShotData(start: position, end: end, result: .hit, hasImpact: true))
                feedback(.enemy, at: position)
                state.message = "Colpo del \(drone.kind.label)! Riparati dietro una copertura reale."
            }
            if rules.isFinished { return }
        }

        let speed = decision.speed * logical.speed * rules.speedMultiplier
        let otherDrones = obstacles(excluding: drone.id)
        if speed > 0 && (decision.wantsPath || drone.autonomy.route.isEmpty) && !drone.isPlanning && now >= drone.autonomy.nextPlanTime {
            requestPath(for: drone, camera: camera, worker: worker, others: otherDrones, epoch: currentEpoch)
        }
        guard let proposed = drone.autonomy.propose(from: position, speed: speed, deltaTime: delta,
            radius: drone.radius + safetyMargin, otherDrones: otherDrones) else {
            drone.orient(toward: camera, previous: position, deltaTime: delta)
            return
        }
        let allowed = await worker.canMoveTarget(from: position, to: proposed, radius: drone.radius, margin: safetyMargin)
        guard canAdvance(epoch: currentEpoch), drones[drone.id] === drone else { return }
        let separation = simd_distance(camera, proposed)
        if allowed && (separation >= 0.8 || separation > distance) {
            drone.position = proposed
        } else {
            drone.autonomy.clearRoute()
        }
        drone.orient(toward: camera, previous: position, deltaTime: delta)
    }

    private func requestPath(for drone: ActiveDrone, camera: SIMD3<Float>, worker: ScanSessionDelegate,
                             others: [DroneObstacle], epoch currentEpoch: Int) {
        let start = drone.position
        let decisionState = drone.autonomy.state
        let radius = drone.radius
        drone.isPlanning = true
        drone.autonomy.nextPlanTime = ProcessInfo.processInfo.systemUptime + 0.9
        Task { [weak self, weak drone] in
            let path = await worker.planTargetPath(from: start, player: camera, state: decisionState,
                                                      radius: radius, margin: 0.06, otherDrones: others)
            guard let self, let drone, self.drones[drone.id] === drone else { return }
            drone.isPlanning = false
            guard self.canAdvance(epoch: currentEpoch), drone.autonomy.state == decisionState,
                  simd_distance(start, drone.position) < 0.12, let path else { return }
            drone.autonomy.setRoute(path, player: camera)
        }
    }

    private func canAdvance(epoch currentEpoch: Int) -> Bool {
        epoch == currentEpoch && state.active && !state.paused && !rules.isFinished && !shotInFlight && !Task.isCancelled
    }

    private func obstacles(excluding id: Int?) -> [DroneObstacle] {
        drones.values.filter { $0.id != id }.map { DroneObstacle(center: $0.position, radius: $0.radius + safetyMargin) }
    }

    private func removeDrone(_ id: Int, requeue: Bool) {
        drones.removeValue(forKey: id)?.remove()
        if requeue { rules.discardDrone(id: id) }
    }

    private func removeDrones(requeue: Bool) {
        for id in Array(drones.keys) { removeDrone(id, requeue: requeue) }
    }

    private func finishMatch() {
        epoch += 1
        cancelInput()
        loop?.cancel()
        loop = nil
        removeDrones(requeue: false)
        effects.clear()
        debugRenderer?.clearGame()
        audio.stop()
        haptics.stop()
        state.finished = true
        state.paused = false
        state.message = rules.playerHealth <= 0 ? "Energia esaurita. Partita conclusa." : "Tempo terminato. Partita conclusa."
        recordResult()
        publish()
    }

    private func recordResult() {
        guard !historyRecorded else { return }
        historyRecorded = true
        if rules.stats.elapsed > 0 || rules.stats.shots > 0 { MatchHistory.shared.record(rules.result) }
    }

    private func feedback(_ cue: SoundCue, at point: SIMD3<Float>? = nil) {
        audio.play(cue, at: point)
        haptics.play(cue)
    }

    private var tuning: PerformanceTuning { DevicePerformance.tuning(for: preferences.graphicsProfile) }

    private func noteDebugShot(_ shot: DebugShotData) {
        debugShots.append(shot)
        if debugShots.count > 6 { debugShots.removeFirst(debugShots.count - 6) }
    }

    private func refreshGameDebug(now: Double, worker: ScanSessionDelegate, epoch currentEpoch: Int) {
        let options = preferences.debugOptions
        guard now - lastDebug >= tuning.debugInterval else { return }
        lastDebug = now
        let ordered = drones.values.sorted { $0.id < $1.id }
        lastDroneLabels = ordered.map { "\($0.kind.label) #\($0.id): \($0.label), \($0.autonomy.route.count) punti" }
        state.debugDrones = options.aiStates ? lastDroneLabels : []
        if options.showsGameGeometry {
            let data = ordered.map { DebugDroneData(position: $0.position, radius: $0.radius, path: $0.autonomy.route) }
            debugRenderer?.renderGame(drones: data, shots: debugShots, options: options)
        } else { debugRenderer?.clearGame() }
        guard options.obstacleDistance, !ordered.isEmpty else { state.debugClearances = []; return }
        guard !clearanceInFlight else { return }
        clearanceInFlight = true
        let positions = ordered.map { (id: $0.id, kind: $0.kind, point: $0.position) }
        Task { [weak self] in
            var labels: [String] = []
            for drone in positions {
                let clearance = await worker.debugClearance(at: drone.point)
                labels.append("\(drone.kind.label) #\(drone.id): raggio libero \(String(format: "%.2f", clearance)) m")
            }
            guard let self, self.epoch == currentEpoch else { return }
            self.clearanceInFlight = false
            guard self.state.active, !self.state.paused, !self.rules.isFinished else { return }
            self.lastClearances = labels
            self.state.debugClearances = self.preferences.debugOptions.obstacleDistance ? labels : []
            self.publish()
        }
    }

    func diagnosticReport() -> GameDiagnosticReport? {
        guard state.active else { return lastDiagnosticReport }
        return GameDiagnosticReport(configuration: rules.configuration, statistics: rules.stats,
            playerEnergy: rules.playerHealth, shield: rules.playerShield, weaponEnergy: rules.weaponEnergy,
            heat: rules.heat, wave: rules.wave, droneStates: lastDroneLabels, clearances: lastClearances,
            recentShotResults: debugShots.map { $0.result.rawValue })
    }

    private func publish() {
        let stats = rules.stats
        state.finished = rules.isFinished
        state.hasTarget = !drones.isEmpty
        state.activeDrones = drones.count
        if drones.isEmpty { state.targetBearing = nil }
        if !preferences.debugOptions.aiStates { state.debugDrones = [] }
        if !preferences.debugOptions.obstacleDistance { state.debugClearances = [] }
        state.score = stats.score
        state.shots = stats.shots
        state.hits = stats.hits
        state.kills = stats.kills
        state.combo = stats.combo
        state.bestStreak = stats.bestStreak
        state.elapsed = stats.elapsed
        state.accuracy = Double(stats.precision)
        state.playerEnergy = Int(rules.playerHealth.rounded())
        state.shield = rules.playerShield
        state.weaponEnergy = rules.weaponEnergy
        state.heat = rules.heat
        state.weaponName = rules.configuration.weapon.label
        state.modeName = rules.configuration.mode.label
        state.isSurvival = rules.configuration.mode == .survival
        state.reloadRemaining = rules.reloadRemaining
        state.overheated = rules.isOverheated
        state.wave = rules.wave
        state.remainingTime = rules.remainingTime.map { Double($0) }
        state.bonusName = rules.availableBonus?.label
        state.canUseBonus = state.active && !state.paused && !rules.isFinished && rules.availableBonus != nil
        state.charging = rules.isCharging
        state.chargeProgress = Double(rules.charge / 100)
        state.canFire = state.active && !state.paused && !rules.isFinished && (fireHeld || rules.canFire || rules.isCharging || rules.canBeginCharge)
        if let first = drones.values.min(by: { $0.id < $1.id }), let logical = rules.drone(id: first.id) {
            state.droneEnergy = Int((logical.health / max(1, logical.maxHealth) * 100).rounded())
            state.droneState = rules.configuration.mode == .training && rules.configuration.trainingTarget == .staticTarget ? "Bersaglio statico" : first.label
        } else {
            state.droneEnergy = 0
            state.droneState = "In attesa"
        }
        onChange(state)
    }
}
