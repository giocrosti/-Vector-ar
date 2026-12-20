import ARKit
import Foundation
import VectorARCore
import simd

/// ARKit delivers every callback on this serial queue. Commands from the UI are
/// enqueued there too. Only immutable snapshots leave the queue, never ARFrames.
final class ScanSessionDelegate: NSObject, ARSessionDelegate, @unchecked Sendable {
    let queue = DispatchQueue(label: "it.vectorar.scan", qos: .userInitiated)
    private let navigationQueue = DispatchQueue(label: "it.vectorar.navigation", qos: .userInitiated)
    private let publish: @MainActor @Sendable (Int, ScanSnapshot) -> Void
    private let profile: GraphicsProfile
    private var tuning: PerformanceTuning
    private var revision = 0
    private var status: ScanSnapshot
    private var grid: ScanOccupancyGrid
    private var meshes: [UUID: WorldMesh] = [:]
    private var planes: [UUID: ARPlaneAnchor.Alignment] = [:]
    private var barrierCells: Set<SIMD3<Int>> = []
    private var barrierColliders: [CollisionMesh] = []
    private var lastMeshUpdate: [UUID: TimeInterval] = [:]
    private var pendingMeshUpdates: [UUID: TimeInterval] = [:]
    private var observedAngles: Set<Int> = []
    private var lastSample = -Double.infinity
    private var lastDepth = -Double.infinity
    private var lastReport = -Double.infinity
    private var fpsStart: TimeInterval?
    private var frameCount = 0
    private var interrupted = false
    private var recoveryStart: TimeInterval?
    private var recovering: Bool
    private var normalSince: TimeInterval?
    private var failed = false

    init(initial: ScanSnapshot, restoring: Bool, profile: GraphicsProfile,
         publish: @escaping @MainActor @Sendable (Int, ScanSnapshot) -> Void) {
        self.publish = publish
        self.profile = profile
        tuning = DevicePerformance.tuning(for: profile)
        self.status = initial
        self.recovering = restoring
        grid = Self.makeGrid(radius: initial.arenaRadius)
        super.init()
    }

    private static func makeGrid(radius: Float) -> ScanOccupancyGrid {
        ScanOccupancyGrid(halfExtent: SIMD3(radius, 1.8, radius))
    }

    func configure(revision: Int, radius: Float, barriers: [ScanBarrier], resuming: Bool) {
        queue.async { [self] in
            self.revision = revision
            status.isReady = false
            if radius != status.arenaRadius {
                status.arenaRadius = radius
                grid = grid.resized(halfExtent: SIMD3(radius, 1.8, radius))
                for mesh in meshes.values {
                    for point in mesh.vertices { grid.markOccupied(at: point) }
                }
                lastDepth = -.infinity
            }
            status.barrierCount = barriers.count
            barrierCells.removeAll(keepingCapacity: true)
            barrierColliders = barriers.map { CollisionMesh.box(center: $0.position, size: ScanBarrier.size, yaw: $0.yaw) }
            for barrier in barriers { indexBarrier(barrier) }
            if resuming {
                interrupted = false
                startRecovery()
            }
            lastReport = -.infinity
        }
    }

    /// Keep artificial barriers out of the measured coverage denominator and numerator.
    private func indexBarrier(_ barrier: ScanBarrier) {
        let half = ScanBarrier.size * 0.5
        let step = grid.resolution / 2
        let rotation = simd_quatf(angle: barrier.yaw, axis: SIMD3(0, 1, 0))
        for x in stride(from: -half.x, through: half.x, by: step) {
            for y in stride(from: -half.y, through: half.y, by: step) {
                for z in [-half.z, 0, half.z] {
                    let p = (barrier.position + rotation.act(SIMD3(x, y, z))) / grid.resolution
                    guard simd_length_squared(p) < 1_000_000 else { continue }
                    barrierCells.insert(SIMD3(Int(floor(p.x)), Int(floor(p.y)), Int(floor(p.z))))
                }
            }
        }
    }

    private func startRecovery() {
        recovering = true
        recoveryStart = nil
        normalSince = nil
        fpsStart = nil
        lastDepth = -.infinity
        lastReport = -.infinity
        status.suspend("Rilocalizzazione", "Inquadra una zona già scansionata.")
    }

    func sessionWasInterrupted(_ session: ARSession) {
        interrupted = true
        status.suspend("Interruzione", "Scansione sospesa. Attendi il ritorno della fotocamera.")
        report()
    }

    func sessionInterruptionEnded(_ session: ARSession) {
        interrupted = false
        startRecovery()
        report()
    }

    func sessionShouldAttemptRelocalization(_ session: ARSession) -> Bool { true }

    func session(_ session: ARSession, didFailWithError error: any Error) {
        fail("Sessione AR non disponibile (codice \((error as NSError).code)). Reimposta la scansione.")
    }

    private func fail(_ message: String) {
        failed = true
        status.suspend("Scansione sospesa", message)
        status.errorMessage = message
        report()
    }

    func session(_ session: ARSession, didAdd anchors: [ARAnchor]) { update(anchors) }
    func session(_ session: ARSession, didUpdate anchors: [ARAnchor]) { update(anchors) }

    private func update(_ anchors: [ARAnchor]) {
        guard !failed, !interrupted, !recovering else { return }
        for anchor in anchors {
            if let mesh = anchor as? ARMeshAnchor {
                let now = ProcessInfo.processInfo.systemUptime
                if let last = lastMeshUpdate[anchor.identifier], now - last < tuning.meshInterval {
                    if pendingMeshUpdates[anchor.identifier] == nil { pendingMeshUpdates[anchor.identifier] = now }
                    continue
                }
                lastMeshUpdate[anchor.identifier] = now
                pendingMeshUpdates.removeValue(forKey: anchor.identifier)
                let copy = WorldMesh(mesh)
                meshes[anchor.identifier] = copy
                if let copy {
                    for vertex in copy.vertices { grid.markOccupied(at: vertex) }
                }
            } else if let plane = anchor as? ARPlaneAnchor {
                planes[anchor.identifier] = plane.alignment
            }
        }
    }

    func session(_ session: ARSession, didRemove anchors: [ARAnchor]) {
        for anchor in anchors {
            meshes.removeValue(forKey: anchor.identifier)
            lastMeshUpdate.removeValue(forKey: anchor.identifier)
            pendingMeshUpdates.removeValue(forKey: anchor.identifier)
            planes.removeValue(forKey: anchor.identifier)
        }
        // Historical occupied evidence stays blocked until a fresh scan.
    }

    func session(_ session: ARSession, didUpdate frame: ARFrame) {
        guard !failed, !interrupted else { return }
        let now = frame.timestamp
        if recovering {
            if recoveryStart == nil { recoveryStart = now }
            if let recoveryStart, now - recoveryStart > 20 {
                fail("Rilocalizzazione non riuscita. Reimposta la scansione e inquadra di nuovo la stanza.")
                return
            }
        }
        switch frame.camera.trackingState {
        case .notAvailable:
            suspend("Non disponibile", "Attendi il ritorno del tracking.")
            return
        case .limited(let reason):
            switch reason {
            case .initializing: suspend("Avvio", "Muovi lentamente l’iPhone verso una superficie illuminata.")
            case .excessiveMotion: suspend("Movimento rapido", "Rallenta e tieni fermo l’iPhone.")
            case .insufficientFeatures: suspend("Pochi dettagli", "Inquadra oggetti ben illuminati e con dettagli visibili.")
            case .relocalizing:
                if !recovering { startRecovery(); report() }
                suspend("Rilocalizzazione", "Inquadra una zona già scansionata.")
            @unknown default: suspend("Tracking limitato", "Attendi il ritorno del tracking.")
            }
            return
        case .normal: break
        @unknown default:
            suspend("Non disponibile", "Attendi il ritorno del tracking.")
            return
        }
        if normalSince == nil { normalSince = now }
        if recovering {
            guard let normalSince, now - normalSince >= 1,
                  frame.worldMappingStatus == .mapped || frame.worldMappingStatus == .extending else { return }
            recovering = false
            meshes.removeAll(keepingCapacity: true)
            lastMeshUpdate.removeAll(keepingCapacity: true)
            pendingMeshUpdates.removeAll(keepingCapacity: true)
            planes.removeAll(keepingCapacity: true)
            update(frame.anchors)
        }

        measureFPS(at: now)
        let thermal = ProcessInfo.processInfo.thermalState
        tuning = DevicePerformance.tuning(for: profile)
        if thermal == .critical {
            status.thermalState = "Critico"
            fail("Temperatura critica. Lascia raffreddare l’iPhone e reimposta la scansione.")
            return
        }
        if !pendingMeshUpdates.isEmpty {
            let uptime = ProcessInfo.processInfo.systemUptime
            let currentIDs = Set(frame.anchors.map(\.identifier))
            for id in Array(pendingMeshUpdates.keys) where !currentIDs.contains(id) {
                pendingMeshUpdates.removeValue(forKey: id)
            }
            let eligible = pendingMeshUpdates.keys.filter { uptime - (lastMeshUpdate[$0] ?? 0) >= tuning.meshInterval }
                .sorted { pendingMeshUpdates[$0, default: 0] < pendingMeshUpdates[$1, default: 0] }
            let budget = tuning.preferredFPS == 30 ? 2 : 5
            let ids = Set(eligible.prefix(budget))
            if !ids.isEmpty { update(frame.anchors.filter { ids.contains($0.identifier) }) }
        }
        let c = frame.camera.transform.columns.3
        let camera = SIMD3(c.x, c.y, c.z)
        if now - lastSample >= tuning.scanInterval {
            lastSample = now
            DepthSampler.sample(frame, step: tuning.depthStep) { point in
                grid.observe(camera: camera, surface: point)
                lastDepth = now
                let ray = point - camera
                guard ray.x * ray.x + ray.z * ray.z > 0.25 else { return }
                let angle = atan2(ray.x, -ray.z) / (Float.pi / 12)
                observedAngles.insert((Int(floor(angle)) + 27) % 24)
            }
        }
        guard now - lastReport >= 0.25 else { return }
        lastReport = now
        status.isTrackingNormal = true
        status.tracking = "Stabile"
        status.preferredFPS = tuning.preferredFPS
        status.profile = profile.label
        status.thermalState = switch thermal {
        case .nominal: "Normale"
        case .fair: "Moderato"
        case .serious: "Elevato"
        case .critical: "Critico"
        @unknown default: "Sconosciuto"
        }
        status.boundaryWarning = max(abs(c.x), abs(c.z)) >= status.arenaRadius - 0.4
        status.geometryFresh = isGeometryFresh
        summarize(hasDepth: now - lastDepth < 1)
        status.canSaveEnvironment = status.geometryFresh && frame.worldMappingStatus == .mapped && status.triangleCount > 0 && now - lastDepth < 1
        report()
    }

    private func suspend(_ tracking: String, _ guidance: String) {
        normalSince = nil
        fpsStart = nil
        lastDepth = -.infinity
        lastReport = -.infinity
        guard status.tracking != tracking || status.instruction != guidance else { return }
        status.suspend(tracking, guidance)
        report()
    }

    private func measureFPS(at now: TimeInterval) {
        guard let start = fpsStart else { fpsStart = now; frameCount = 0; return }
        frameCount += 1
        let elapsed = now - start
        guard elapsed >= 1 else { return }
        status.fps = Double(frameCount) / elapsed
        status.frameTimeMS = 1_000 * elapsed / Double(frameCount)
        fpsStart = now
        frameCount = 0
    }

    private func summarize(hasDepth: Bool) {
        let summary = grid.summary
        let blocked = barrierCells.lazy.filter { [self] cell in
            let center = (SIMD3<Float>(cell) + SIMD3<Float>(repeating: 0.5)) * grid.resolution
            return grid.state(at: center) == .free
        }.count
        status.freeCells = summary.freeCells - blocked
        status.occupiedCells = summary.occupiedCells + blocked
        status.totalCells = summary.totalCells
        status.freeVolume = Double(status.freeCells) * pow(Double(grid.resolution), 3)
        status.coverage = summary.observedFraction
        status.anchorCount = meshes.count
        status.triangleCount = meshes.values.reduce(0) { $0 + $1.triangleIndices.count / 3 }
        var surfaces = meshes.values.reduce(into: Set<String>()) { $0.formUnion($1.surfaces) }
        let horizontal = planes.values.contains(.horizontal)
        let vertical = planes.values.contains(.vertical)
        if horizontal { surfaces.insert("Piano orizzontale") }
        if vertical { surfaces.insert("Piano verticale") }
        status.surfaces = surfaces.sorted()
        let sectors = ["davanti", "destra", "dietro", "sinistra"]
        status.unobservedSectors = sectors.indices.compactMap { index in
            observedAngles.filter { $0 / 6 == index }.count < 3 ? sectors[index] : nil
        }

        status.isReady = false
        if status.boundaryWarning {
            status.instruction = "Sei vicino al limite dell’arena o oltre. Fermati e controlla lo spazio."
        } else if !status.geometryFresh {
            status.instruction = "Geometria in aggiornamento. Attendi prima di giocare."
        } else if !hasDepth {
            status.instruction = "Inquadra una superficie opaca entro 5 metri."
        } else if status.quickPlay {
            status.isReady = ArenaSafety.localSpaceReady(freshGeometry: status.geometryFresh,
                recentDepth: hasDepth, freeCells: status.freeCells)
            status.instruction = status.isReady ? "Rilevamento in tempo reale" : "Inquadra uno spazio libero."
        } else if !surfaces.contains("Pavimento") && !horizontal {
            status.instruction = "Inquadra il pavimento."
        } else if !surfaces.contains("Parete") && !vertical {
            status.instruction = "Scansiona le pareti."
        } else if !status.unobservedSectors.isEmpty {
            status.instruction = "Ruota lentamente l’iPhone e inquadra gli angoli della stanza."
        } else if status.triangleCount < 100 || status.freeVolume < 3 || status.coverage < min(0.05, 6 / (4 * pow(Double(status.arenaRadius), 2) * 3.6)) {
            status.instruction = "Completa la scansione delle zone senza mesh."
        } else {
            status.isReady = true
            status.instruction = "Ambiente pronto. Verifica gli ostacoli e i limiti dell’arena."
        }
    }

    private func report() {
        DispatchQueue.main.async { [publish, revision, status] in publish(revision, status) }
    }

    // Physics queries run on the same queue as depth and mesh ingestion so every
    // result uses a consistent generation of the observed environment.
    private var isGeometryFresh: Bool {
        let now = ProcessInfo.processInfo.systemUptime
        return pendingMeshUpdates.values.allSatisfy { now - $0 <= max(0.35, tuning.meshInterval * 2.5) }
    }

    private var canEvaluateArena: Bool {
        status.safety.allowsPlay && !failed && !interrupted && !recovering && isGeometryFresh
    }

    private var collisionMeshes: [CollisionMesh] {
        meshes.values.map(\.collider) + barrierColliders
    }

    func findTarget(camera: SIMD3<Float>, forward: SIMD3<Float>, radius: Float, margin: Float,
                    otherDrones: [DroneObstacle] = []) async -> SIMD3<Float>? {
        await withCheckedContinuation { continuation in
            queue.async { [self] in
                guard canEvaluateArena else { continuation.resume(returning: nil); return }
                let horizontal = SIMD3<Float>(forward.x, 0, forward.z)
                guard simd_length_squared(horizontal) > 0.04 else { continuation.resume(returning: nil); return }
                let ahead = simd_normalize(horizontal)
                let side = SIMD3<Float>(-ahead.z, 0, ahead.x)
                let colliders = collisionMeshes
                let distances: [Float] = [2.2, 1.8, 1.4, 2.8, 1.1]
                let flank: Float = otherDrones.isEmpty ? -1 : 1
                let offsets: [Float] = [0.6 * flank, -0.6 * flank, 0.3 * flank, -0.3 * flank, 0, -0.9, 0.9]
                let heights: [Float] = [0, -0.2, 0.2, 0.4, -0.4]
                for distance in distances {
                    for offset in offsets {
                        for height in heights {
                            let point = camera + ahead * distance + side * offset + SIMD3(0, height, 0)
                            guard otherDrones.allSatisfy({ simd_distance(point, $0.center) > radius + margin + $0.radius }) else { continue }
                            guard ArenaCollision.canMove(from: point, to: point, radius: radius, margin: margin, meshes: colliders, grid: grid) else { continue }
                            let visible = ArenaCollision.shot(origin: camera, direction: point - camera,
                                targetCenter: point, targetRadius: radius, meshes: colliders, grid: grid, maxDistance: 5)
                            if visible == .hit {
                                continuation.resume(returning: point)
                                return
                            }
                        }
                    }
                }
                continuation.resume(returning: nil)
            }
        }
    }

    func canMoveTarget(from: SIMD3<Float>, to: SIMD3<Float>, radius: Float, margin: Float) async -> Bool {
        await withCheckedContinuation { continuation in
            queue.async { [self] in
                continuation.resume(returning: canEvaluateArena && ArenaCollision.canMove(
                    from: from, to: to, radius: radius, margin: margin, meshes: collisionMeshes, grid: grid
                ))
            }
        }
    }

    func observeDrone(position: SIMD3<Float>, approvedEnd: SIMD3<Float>, camera: SIMD3<Float>,
                      radius: Float, margin: Float) async -> DroneEnvironmentObservation {
        await withCheckedContinuation { continuation in
            queue.async { [self] in
                guard canEvaluateArena else {
                    continuation.resume(returning: DroneEnvironmentObservation(available: false, currentClear: false, motionClear: false, lineOfSight: false))
                    return
                }
                let colliders = collisionMeshes
                let currentClear = ArenaCollision.canMove(from: position, to: position, radius: radius, margin: margin, meshes: colliders, grid: grid)
                let moving = simd_distance(position, approvedEnd) > 0.002
                let motionClear = currentClear && (!moving || ArenaCollision.canMove(from: position, to: approvedEnd, radius: radius, margin: margin, meshes: colliders, grid: grid))
                let line = currentClear && ArenaCollision.shot(origin: position, direction: camera - position,
                    targetCenter: camera, targetRadius: 0.18, meshes: colliders, grid: grid, maxDistance: 5) == .hit
                continuation.resume(returning: DroneEnvironmentObservation(available: true, currentClear: currentClear, motionClear: motionClear, lineOfSight: line))
            }
        }
    }

    func approveProjectile(from: SIMD3<Float>, to: SIMD3<Float>, radius: Float) async -> Float? {
        await withCheckedContinuation { continuation in
            queue.async { [self] in
                guard canEvaluateArena else { continuation.resume(returning: nil); return }
                continuation.resume(returning: ArenaCollision.projectileTravelDistance(from: from, to: to,
                    radius: radius, meshes: collisionMeshes, grid: grid))
            }
        }
    }

    func evaluateShot(origin: SIMD3<Float>, direction: SIMD3<Float>, center: SIMD3<Float>, radius: Float, maxDistance: Float = 5) async -> ShotResult {
        await withCheckedContinuation { continuation in
            queue.async { [self] in
                guard canEvaluateArena else { continuation.resume(returning: .blocked); return }
                continuation.resume(returning: ArenaCollision.shot(origin: origin, direction: direction,
                    targetCenter: center, targetRadius: radius, meshes: collisionMeshes, grid: grid, maxDistance: maxDistance))
            }
        }
    }

    func traceVisualDistance(origin: SIMD3<Float>, direction: SIMD3<Float>, maxDistance: Float) async -> Float {
        await withCheckedContinuation { continuation in
            queue.async { [self] in
                guard canEvaluateArena else { continuation.resume(returning: 0); return }
                continuation.resume(returning: ArenaCollision.visibleRayLength(origin: origin, direction: direction,
                    maxDistance: maxDistance, meshes: collisionMeshes, grid: grid))
            }
        }
    }

    func debugGeometry(options: GameDebugOptions, around center: SIMD3<Float>) async -> EnvironmentDebugData {
        await withCheckedContinuation { continuation in
            queue.async { [self] in
                guard status.isTrackingNormal, !failed, !interrupted, !recovering else {
                    continuation.resume(returning: EnvironmentDebugData()); return
                }
                var result = EnvironmentDebugData(resolution: grid.resolution)
                if options.voxels || options.navigable {
                    let samples = grid.sampleDebug(around: center, halfExtent: 1.5,
                        maxCount: tuning.preferredFPS == 30 ? 90 : 180, includeUnknown: options.voxels)
                    if options.voxels { result.voxels = samples }
                    if options.navigable {
                        let colliders = collisionMeshes
                        result.navigable = samples.lazy.filter { $0.state == .free }.prefix(50).compactMap { voxel in
                            ArenaCollision.canMove(from: voxel.center, to: voxel.center, radius: 0.2, margin: 0.06,
                                                   meshes: colliders, grid: grid) ? voxel.center : nil
                        }
                    }
                }
                if options.normals {
                    for mesh in meshes.values {
                        let count = mesh.triangleIndices.count / 3
                        guard count > 0 else { continue }
                        let strideValue = max(1, count / 10)
                        for face in stride(from: 0, to: count, by: strideValue) {
                            let indices = mesh.triangleIndices
                            let i = face * 3
                            let a = Int(indices[i]), b = Int(indices[i + 1]), c = Int(indices[i + 2])
                            guard mesh.vertices.indices.contains(a), mesh.vertices.indices.contains(b), mesh.vertices.indices.contains(c) else { continue }
                            let p = mesh.vertices[a], q = mesh.vertices[b], r = mesh.vertices[c]
                            let centroid = (p + q + r) / 3
                            let normal = simd_cross(q - p, r - p)
                            guard simd_length_squared(normal) > 0.000001, simd_distance(centroid, center) <= 3 else { continue }
                            result.normals.append(DebugLine(start: centroid, end: centroid + simd_normalize(normal) * 0.12))
                            if result.normals.count >= 72 { break }
                        }
                        if result.normals.count >= 72 { break }
                    }
                }
                continuation.resume(returning: result)
            }
        }
    }

    func debugClearance(at position: SIMD3<Float>) async -> Float {
        await withCheckedContinuation { continuation in
            queue.async { [self] in
                guard canEvaluateArena else { continuation.resume(returning: 0); return }
                continuation.resume(returning: ArenaCollision.verifiedClearance(at: position, meshes: collisionMeshes, grid: grid))
            }
        }
    }

    func planTargetPath(from position: SIMD3<Float>, player: SIMD3<Float>, state: DroneState,
                        radius: Float, margin: Float, otherDrones: [DroneObstacle] = []) async -> [SIMD3<Float>]? {
        await withCheckedContinuation { continuation in
            queue.async { [self] in
                guard canEvaluateArena else { continuation.resume(returning: nil); return }
                let observed = grid
                let colliders = collisionMeshes + otherDrones.map {
                    CollisionMesh.box(center: $0.center, size: SIMD3(repeating: $0.radius * 2), yaw: 0)
                }
                let pathBudget = tuning.pathBudget
                // Path search uses immutable values on its own queue. Every step
                // is revalidated against live observations before execution.
                navigationQueue.async {
                    let delta = position - player
                    let away = SIMD3<Float>(delta.x, 0, delta.z)
                    let axis = simd_length_squared(away) > 0.001 ? simd_normalize(away) : SIMD3<Float>(1, 0, 0)
                    let side = SIMD3<Float>(-axis.z, 0, axis.x)
                    var directions: [SIMD3<Float>] = [axis, side, -side, -axis,
                        simd_normalize(axis + side), simd_normalize(axis - side),
                        simd_normalize(-axis + side), simd_normalize(-axis - side)]
                    if state == .engage { directions.swapAt(0, 1) }
                    let center = state == .search || state == .reposition ? player : position
                    let radii: [Float] = state == .search || state == .reposition ? [1.5, 2.2] : [1.1, 0.65, 0.35]
                    let firstHeight: Float = position.y > player.y ? -0.24 : 0.24
                    let verticalOffsets: [Float] = [firstHeight, 0, -firstHeight]
                    var attemptedRoutes = 0
                    for range in radii {
                        for direction in directions {
                            for height in verticalOffsets {
                                let goal = center + direction * range + SIMD3(0, height, 0)
                                guard simd_distance(goal, player) >= 1.0,
                                      ArenaCollision.canMove(from: goal, to: goal, radius: radius, margin: margin,
                                                             meshes: colliders, grid: observed) else { continue }
                                if state == .evade && simd_distance(goal, player) <= simd_distance(position, player) { continue }
                                if state == .search || state == .reposition || state == .engage || state == .reload {
                                    let line = ArenaCollision.shot(origin: goal, direction: player - goal,
                                        targetCenter: player, targetRadius: 0.15, meshes: colliders, grid: observed, maxDistance: 5)
                                    if state == .reload {
                                        guard line == .blocked else { continue }
                                    } else {
                                        guard line == .hit && simd_distance(goal, player) >= 1.2 && simd_distance(goal, player) <= 4 else { continue }
                                    }
                                }
                                attemptedRoutes += 1
                                if let path = ArenaNavigation.path(from: position, to: goal, radius: radius, margin: margin,
                                                                   meshes: colliders, grid: observed, maxExpandedNodes: pathBudget), !path.isEmpty {
                                    continuation.resume(returning: path)
                                    return
                                }
                                if attemptedRoutes >= 4 {
                                    continuation.resume(returning: nil)
                                    return
                                }
                            }
                        }
                    }
                    continuation.resume(returning: nil)
                }
            }
        }
    }
}
