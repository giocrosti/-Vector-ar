import ARKit
import Foundation
import VectorARCore
import simd

/// ARKit delivers every callback on this serial queue. Commands from the UI are
/// enqueued there too. Only immutable snapshots leave the queue, never ARFrames.
final class ScanSessionDelegate: NSObject, ARSessionDelegate, @unchecked Sendable {
    let queue = DispatchQueue(label: "it.vectorar.scan", qos: .userInitiated)
    private let publish: @MainActor @Sendable (Int, ScanSnapshot) -> Void
    private var revision = 0
    private var status: ScanSnapshot
    private var grid: ScanOccupancyGrid
    private var meshes: [UUID: WorldMesh] = [:]
    private var planes: [UUID: ARPlaneAnchor.Alignment] = [:]
    private var barrierCells: Set<SIMD3<Int>> = []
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

    init(initial: ScanSnapshot, restoring: Bool, publish: @escaping @MainActor @Sendable (Int, ScanSnapshot) -> Void) {
        self.publish = publish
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
            if radius != status.arenaRadius {
                status.arenaRadius = radius
                grid = Self.makeGrid(radius: radius)
                for mesh in meshes.values {
                    for point in mesh.vertices { grid.markOccupied(at: point) }
                }
                observedAngles.removeAll()
                lastDepth = -.infinity
            }
            status.barrierCount = barriers.count
            barrierCells.removeAll(keepingCapacity: true)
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
            planes.removeAll(keepingCapacity: true)
            update(frame.anchors)
        }

        measureFPS(at: now)
        let thermal = ProcessInfo.processInfo.thermalState
        let reduced = thermal == .serious || ProcessInfo.processInfo.isLowPowerModeEnabled
        if thermal == .critical {
            status.thermalState = "Critico"
            fail("Temperatura critica. Lascia raffreddare l’iPhone e reimposta la scansione.")
            return
        }
        let c = frame.camera.transform.columns.3
        let camera = SIMD3(c.x, c.y, c.z)
        if now - lastSample >= (reduced ? 0.4 : 0.15) {
            lastSample = now
            DepthSampler.sample(frame, step: reduced ? 16 : 10) { point in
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
        status.thermalState = switch thermal {
        case .nominal: "Normale"
        case .fair: "Moderato"
        case .serious: "Elevato"
        case .critical: "Critico"
        @unknown default: "Sconosciuto"
        }
        status.boundaryWarning = max(abs(c.x), abs(c.z)) >= status.arenaRadius - 0.4
        summarize(hasDepth: now - lastDepth < 1)
        status.canSaveEnvironment = frame.worldMappingStatus == .mapped && status.triangleCount > 0 && now - lastDepth < 1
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
        } else if !hasDepth {
            status.instruction = "Inquadra una superficie opaca entro 5 metri."
        } else if !surfaces.contains("Pavimento") && !horizontal {
            status.instruction = "Inquadra il pavimento."
        } else if !surfaces.contains("Parete") && !vertical {
            status.instruction = "Scansiona le pareti."
        } else if !status.unobservedSectors.isEmpty {
            status.instruction = "Ruota lentamente l’iPhone e inquadra gli angoli della stanza."
        } else if status.triangleCount < 100 || status.freeVolume < 3 || status.coverage < 0.05 {
            status.instruction = "Completa la scansione delle zone senza mesh."
        } else {
            status.isReady = true
            status.instruction = "Ambiente pronto. Verifica gli ostacoli e i limiti dell’arena."
        }
    }

    private func report() {
        DispatchQueue.main.async { [publish, revision, status] in publish(revision, status) }
    }
}
