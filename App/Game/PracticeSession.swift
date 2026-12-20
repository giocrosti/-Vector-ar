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
    var ammo = 0
    var magazineCapacity = 0
    var reloadProgress = 1.0
    var needsReload = false
    var shotSequence = 0
    var incomingShots = 0
    var attackWarning = false
    var weaponMode = "Tiro singolo"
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
    private var metrics = GameplayMetrics()
    private var settings = GameplayTuning()
    private var rules = MatchRules(configuration: MatchConfiguration())
    private weak var view: ARView?
    private var worker: ScanSessionDelegate?
    private var loop: Task<Void, Never>?
    private var renderLoop: Task<Void, Never>?
    private var lastRenderTime = 0.0
    private var previousPlayerPosition: SIMD3<Float>?
    private var projectiles: [Int: EnemyProjectile] = [:]
    private var nextProjectileID = 0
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
        settings = TuningStore.shared.tuning
        metrics = GameplayMetrics()
        rules = MatchRules(configuration: configuration, tuning: settings)
        historyRecorded = false
        state = PracticeSnapshot(active: true, message: "Cerco spazio libero verificato per i droni.")
        nextSpawnTime = 0
        lastTickTime = ProcessInfo.processInfo.systemUptime
        publish()
        lastRenderTime = lastTickTime
        previousPlayerPosition = nil
        nextProjectileID = 0
        renderLoop = Task { [weak self] in
            while !Task.isCancelled {
                guard self != nil else { return }
                self?.renderFrame()
                try? await Task.sleep(for: .milliseconds(16))
            }
        }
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
        renderLoop?.cancel()
        renderLoop = nil
        removeProjectiles()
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
            lastRenderTime = lastTickTime
            previousPlayerPosition = nil
            audio.start()
            publish()
        }
    }

    func pauseForUnsafeTracking() {
        guard state.active, !state.paused, !rules.isFinished else { return }
        metrics.record("pause.tracking")
        suspend(message: "Tracking o confini non sicuri. Fermati e riprendi quando l’ambiente è stabile.")
    }

    private func suspend(message: String) {
        epoch += 1
        cancelInput()
        removeDrones(requeue: true)
        removeProjectiles()
        previousPlayerPosition = nil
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
        state.shotSequence += 1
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
            metrics.record("shot.blocked")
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
        defer { metrics.recordSimulation(milliseconds: (ProcessInfo.processInfo.systemUptime - now) * 1000) }
        // Start timing at the first target or the first weapon action.
        if !drones.isEmpty || rules.stats.elapsed > 0 || rules.stats.shots > 0 || rules.isCharging {
            rules.update(deltaTime: Float(max(0, now - lastTickTime)))
        }
        lastTickTime = now
        if rules.isFinished { finishMatch(); return }

        if rules.configuration.weapon == .flux && fireHeld && rules.canFire { submitShot() }
        if accessibilityCharge && rules.canFire { accessibilityCharge = false; submitShot() }

        for projectile in projectiles.values { planProjectile(projectile, worker: worker, epoch: epoch) }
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
                drone.autonomy.acceleration = 2.8 * settings.droneAccelerationMultiplier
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
            let orientation = view.window?.windowScene?.interfaceOrientation ?? .landscapeRight
            let screen = simd_inverse(frame.camera.viewMatrix(for: orientation))
            let right = SIMD3(screen.columns.0.x, screen.columns.0.y, screen.columns.0.z)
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
        let endpoint = drone.motionEnd
        let observation = await worker.observeDrone(position: position, approvedEnd: endpoint, camera: camera,
            radius: drone.radius, margin: safetyMargin)
        guard canAdvance(epoch: currentEpoch), drones[drone.id] === drone else { return }
        guard observation.available else {
            drone.stopMotion()
            drone.clearAttack()
            drone.autonomy.clearRoute()
            return
        }
        guard observation.currentClear else { removeDrone(drone.id, requeue: true); return }
        if !observation.motionClear {
            metrics.record("drone.stopped.geometry")
            drone.stopMotion()
            drone.autonomy.clearRoute()
        }

        drone.updateVisibility(camouflaged: rules.configuration.mode != .training && rules.isCamouflaged(id: drone.id))
        DroneVisual.setDetail(drone.model, enabled: tuning.preferredFPS == 60 && distance < 3.5)
        DroneVisual.setShield(drone.model, active: logical.shield > 0)
        let now = ProcessInfo.processInfo.systemUptime
        let (decision, delta) = drone.autonomy.update(now: now, distance: distance, lineOfSight: observation.lineOfSight)
        drone.autonomy.replanIfPlayerMoved(camera)
        let canAttack = observation.lineOfSight && drone.visible && rules.configuration.mode != .training && !rules.attacksDisabled
        if !canAttack {
            drone.clearAttack()
        } else if let deadline = drone.attackDeadline {
            if now >= deadline {
                drone.clearAttack()
                launchProjectile(from: drone, toward: camera, damage: logical.attackDamage, worker: worker)
            }
        } else if decision.wantsFire && drones.values.filter({ $0.attackDeadline != nil }).count < settings.maxSimultaneousAttackers {
            drone.beginAttack(at: now, duration: 0.45)
        }

        let speed = decision.speed * logical.speed * rules.speedMultiplier * settings.droneSpeedMultiplier
        guard speed > 0 else {
            drone.stopMotion()
            return
        }
        let otherDrones = obstacles(excluding: drone.id)
        let extensionStart = drone.autonomy.continuationStart(from: drone.motionEnd)
        if (drone.autonomy.route.isEmpty || extensionStart != nil)
            && !drone.isPlanning && now >= drone.autonomy.nextPlanTime {
            requestPath(for: drone, camera: camera, worker: worker, others: otherDrones, epoch: currentEpoch)
        }
        guard drone.canQueueMotion else { return }
        let from = drone.motionEnd
        let duration = min(0.30, max(0.09, delta * 1.25))
        guard let proposed = drone.autonomy.propose(from: from, speed: speed, deltaTime: duration,
            radius: drone.radius + safetyMargin, otherDrones: otherDrones), proposed != from else { return }
        let allowed = await worker.canMoveTarget(from: from, to: proposed, radius: drone.radius, margin: safetyMargin)
        guard canAdvance(epoch: currentEpoch), drones[drone.id] === drone,
              simd_distance(from, drone.motionEnd) < 0.002 else { return }
        let separation = simd_distance(camera, proposed)
        if allowed && (separation >= 0.8 || separation > simd_distance(camera, from)) {
            _ = drone.queueMotion(to: proposed, duration: duration)
        } else {
            drone.autonomy.clearRoute()
        }
    }

    private func launchProjectile(from drone: ActiveDrone, toward camera: SIMD3<Float>, damage: Float, worker: ScanSessionDelegate) {
        guard projectiles.count < 12, let view else { return }
        let offset = camera - drone.position
        let distance = simd_length(offset)
        guard distance > 0.65 else { return }
        let direction = offset / distance
        let origin = drone.position + direction * (drone.radius * 0.8)
        let speed: Float = switch drone.kind {
        case .scout: 2.0
        case .sentinel: 2.3
        case .titan: 1.7
        case .phantom: 2.6
        }
        nextProjectileID += 1
        guard let projectile = EnemyProjectile(id: nextProjectileID, origin: origin, direction: direction,
            speed: speed * settings.enemyProjectileSpeedMultiplier, maxDistance: min(5, distance + 0.8), damage: damage, view: view) else { return }
        projectiles[projectile.id] = projectile
        planProjectile(projectile, worker: worker, epoch: epoch)
        audio.play(.enemy, at: origin)
    }

    private func planProjectile(_ projectile: EnemyProjectile, worker: ScanSessionDelegate, epoch currentEpoch: Int) {
        guard !projectile.isPlanning, !projectile.blockedAtEnd, projectile.approvedDistance < 0.75 else { return }
        let distance = min(1.0, projectile.remainingDistance - projectile.approvedDistance)
        guard distance > 0.0001 else { return }
        let start = projectile.approvedEnd
        let end = start + projectile.direction * distance
        let radius = projectile.radius
        projectile.isPlanning = true
        Task { [weak self, weak projectile] in
            let allowed = await worker.approveProjectile(from: start, to: end, radius: radius)
            guard let self, let projectile, self.canAdvance(epoch: currentEpoch),
                  self.projectiles[projectile.id] === projectile else { return }
            if let allowed {
                projectile.approve(from: start, requestedDistance: distance, allowedDistance: allowed)
            } else {
                projectile.isPlanning = false
            }
        }
    }

    private func renderFrame() {
        let now = ProcessInfo.processInfo.systemUptime
        let delta = Float(min(0.05, max(0, now - lastRenderTime)))
        lastRenderTime = now
        guard delta > 0, state.active, !state.paused, !rules.isFinished,
              let frame = view?.session.currentFrame else { return }
        guard case .normal = frame.camera.trackingState else { pauseForUnsafeTracking(); return }
        defer { metrics.recordRendering(milliseconds: (ProcessInfo.processInfo.systemUptime - now) * 1000) }
        let translation = frame.camera.transform.columns.3
        let camera = SIMD3(translation.x, translation.y, translation.z)
        let previous = previousPlayerPosition ?? camera
        previousPlayerPosition = camera
        let detailed = tuning.preferredFPS == 60
        let reduced = effects.reduced
        for drone in drones.values {
            drone.renderFrame(deltaTime: delta, camera: camera, elapsed: Float(now - lastTickTime) + rules.stats.elapsed,
                now: now, detailed: detailed && simd_distance(camera, drone.position) < 3.5, reduced: reduced)
        }
        var changed = false
        for projectile in Array(projectiles.values) {
            let start = projectile.position
            let result = projectile.step(deltaTime: delta, playerFrom: previous, playerTo: camera)
            switch result {
            case .flying:
                continue
            case .hit:
                if rules.applyProjectileDamage(projectile.damage) {
                    audio.play(.hit, at: projectile.position)
                    haptics.play(.enemy)
                    state.message = "Colpito! Schiva i proiettili in arrivo."
                    noteDebugShot(DebugShotData(start: start, end: projectile.position, result: .hit, hasImpact: true))
                }
            case .blocked:
                effects.impact(at: projectile.position, blocked: true)
                noteDebugShot(DebugShotData(start: start, end: projectile.position, result: .blocked, hasImpact: true))
            case .expired:
                break
            }
            projectiles.removeValue(forKey: projectile.id)?.remove()
            changed = true
            if rules.isFinished { finishMatch(); return }
        }
        if changed { publish() }
    }

    private func removeProjectiles() {
        for projectile in projectiles.values { projectile.remove() }
        projectiles.removeAll(keepingCapacity: true)
    }

    private func requestPath(for drone: ActiveDrone, camera: SIMD3<Float>, worker: ScanSessionDelegate,
                             others: [DroneObstacle], epoch currentEpoch: Int) {
        let start = drone.autonomy.continuationStart(from: drone.motionEnd) ?? drone.motionEnd
        let decisionState = drone.autonomy.state
        let radius = drone.radius
        drone.isPlanning = true
        drone.autonomy.nextPlanTime = ProcessInfo.processInfo.systemUptime + 0.35
        Task { [weak self, weak drone] in
            let path = await worker.planTargetPath(from: start, player: camera, state: decisionState,
                                                      radius: radius, margin: 0.06, otherDrones: others)
            guard let self, let drone, self.drones[drone.id] === drone else { return }
            drone.isPlanning = false
            guard self.canAdvance(epoch: currentEpoch), drone.autonomy.state == decisionState, let path else { return }
            let endpoint = drone.motionEnd
            drone.autonomy.appendRoute(path, player: camera, startingAt: start, from: endpoint)
        }
    }

    private func canAdvance(epoch currentEpoch: Int) -> Bool {
        epoch == currentEpoch && state.active && !state.paused && !rules.isFinished && !Task.isCancelled
    }

    private func obstacles(excluding id: Int?) -> [DroneObstacle] {
        drones.values.filter { $0.id != id }.flatMap { drone in
            let center = DroneObstacle(center: drone.position, radius: drone.radius + safetyMargin)
            if simd_distance(drone.position, drone.motionEnd) < 0.005 { return [center] }
            return [center, DroneObstacle(center: drone.motionEnd, radius: drone.radius + safetyMargin)]
        }
    }

    private func removeDrone(_ id: Int, requeue: Bool) {
        drones.removeValue(forKey: id)?.remove()
        if requeue { metrics.record("drone.removed.requeue"); rules.discardDrone(id: id) }
    }

    private func removeDrones(requeue: Bool) {
        for id in Array(drones.keys) { removeDrone(id, requeue: requeue) }
    }

    private func finishMatch() {
        epoch += 1
        cancelInput()
        loop?.cancel()
        loop = nil
        renderLoop?.cancel()
        renderLoop = nil
        removeProjectiles()
        removeDrones(requeue: false)
        effects.clear()
        debugRenderer?.clearGame()
        audio.stop()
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
            recentShotResults: debugShots.map { $0.result.rawValue }, metrics: metrics)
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
        state.ammo = rules.ammoRemaining
        state.magazineCapacity = rules.magazineCapacity
        state.reloadProgress = Double(rules.reloadProgress)
        state.needsReload = rules.needsReload
        state.incomingShots = projectiles.count
        state.attackWarning = !projectiles.isEmpty || drones.values.contains { $0.attackDeadline != nil }
        state.weaponMode = switch rules.configuration.weapon {
        case .pulse, .arc: "Tiro singolo"
        case .flux: "Automatico"
        case .nova: "Carica"
        }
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
