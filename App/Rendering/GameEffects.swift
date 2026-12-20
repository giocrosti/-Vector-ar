import RealityKit
import UIKit
import simd
import VectorARCore

/// Short-lived world-space effects with reusable meshes and bounded entity pools.
@MainActor
final class GameEffects {
    private weak var view: ARView?
    private lazy var beamMesh = MeshResource.generateCylinder(height: 1, radius: 1)
    private lazy var particleMesh = MeshResource.generateBox(size: 1)
    private lazy var pulseMesh = MeshResource.generateSphere(radius: 1)
    private var beams: [BeamSlot] = []
    private var bursts: [BurstSlot] = []
    private var nextBeam = 0
    private var nextBurst = 0

    func connect(_ view: ARView) {
        guard self.view !== view else { return }
        disconnect()
        self.view = view
    }

    var reduced: Bool { GamePreferences.shared.reduceEffects || UIAccessibility.isReduceMotionEnabled }
    private var tuning: PerformanceTuning { DevicePerformance.tuning(for: GamePreferences.shared.graphicsProfile) }

    func beam(origin: SIMD3<Float>, direction: SIMD3<Float>, distance: Float, weapon: WeaponKind? = nil) {
        guard let view, distance.isFinite, distance > 0.19, simd_length_squared(direction) > 0.001 else { return }
        let axis = simd_normalize(direction)
        let start = origin
        let end = origin + axis * distance
        let length = simd_distance(start, end)
        let color: UIColor
        switch weapon {
        case .some(.pulse): color = .cyan
        case .some(.flux): color = UIColor(red: 0.2, green: 0.7, blue: 1, alpha: 1)
        case .some(.nova): color = UIColor(red: 0.45, green: 1, blue: 0.95, alpha: 1)
        case .some(.arc): color = .systemOrange
        case nil: color = .systemRed
        }
        let slot: BeamSlot
        if beams.count < 8 {
            slot = BeamSlot(view: view, mesh: beamMesh, pulseMesh: pulseMesh)
            beams.append(slot)
        } else {
            slot = beams[nextBeam]
            nextBeam = (nextBeam + 1) % beams.count
        }
        slot.show(center: (start + end) * 0.5, axis: axis, length: length,
                  radius: weapon == .nova ? 0.028 : 0.014, color: color,
                  halo: !reduced, duration: 0.085)
    }

    func impact(at point: SIMD3<Float>, destroyed: Bool = false, blocked: Bool = false) {
        guard let view, !reduced, point.x.isFinite, point.y.isFinite, point.z.isFinite else { return }
        let count = min(tuning.particleLimit, destroyed ? 16 : 5)
        guard count > 0 else { return }
        let slot: BurstSlot
        if bursts.count < 4 {
            slot = BurstSlot(view: view, mesh: particleMesh)
            bursts.append(slot)
        } else {
            slot = bursts[nextBurst]
            nextBurst = (nextBurst + 1) % bursts.count
        }
        slot.show(at: point, count: count, destroyed: destroyed, color: blocked ? .systemOrange : .cyan)
    }

    func clear() {
        for beam in beams { beam.hide() }
        for burst in bursts { burst.hide() }
    }

    func disconnect() {
        clear()
        for beam in beams { beam.anchor.removeFromParent() }
        for burst in bursts { burst.anchor.removeFromParent() }
        beams.removeAll()
        bursts.removeAll()
        nextBeam = 0
        nextBurst = 0
        view = nil
    }
}

@MainActor
private final class BeamSlot {
    let anchor = AnchorEntity(world: SIMD3<Float>.zero)
    private let core = ModelEntity()
    private let halo = ModelEntity()
    private let pulse = ModelEntity()
    private let mesh: MeshResource
    private let pulseMesh: MeshResource
    private var generation = 0

    init(view: ARView, mesh: MeshResource, pulseMesh: MeshResource) {
        self.mesh = mesh
        self.pulseMesh = pulseMesh
        anchor.addChild(core)
        anchor.addChild(halo)
        anchor.addChild(pulse)
        view.scene.addAnchor(anchor)
        anchor.isEnabled = false
    }

    func show(center: SIMD3<Float>, axis: SIMD3<Float>, length: Float, radius: Float, color: UIColor, halo enabled: Bool, duration: Double) {
        generation += 1
        let current = generation
        let rotation = simd_quatf(from: SIMD3(0, 1, 0), to: axis)
        core.model = ModelComponent(mesh: mesh, materials: [UnlitMaterial(color: color)])
        core.transform = Transform(scale: SIMD3(radius, length, radius), rotation: rotation, translation: center)
        halo.isEnabled = enabled
        if enabled {
            var glow = UnlitMaterial(color: color)
            glow.blending = .transparent(opacity: .init(floatLiteral: 0.22))
            halo.model = ModelComponent(mesh: mesh, materials: [glow])
            halo.transform = Transform(scale: SIMD3(radius * 2.5, length, radius * 2.5), rotation: rotation, translation: center)
        }
        anchor.components.set(OpacityComponent(opacity: 1))
        anchor.isEnabled = true
        pulse.stopAllAnimations(recursive: false)
        pulse.model = ModelComponent(mesh: pulseMesh, materials: [UnlitMaterial(color: .white)])
        let pulseScale = SIMD3<Float>(radius * 1.5, radius * 1.5, radius * 1.5)
        pulse.transform = Transform(scale: pulseScale, rotation: rotation, translation: center - axis * (length / 2))
        pulse.move(to: Transform(scale: pulseScale, rotation: rotation, translation: center + axis * (length / 2)),
            relativeTo: anchor, duration: duration * 0.7, timingFunction: .linear)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration * 0.7))
            if let self, self.generation == current { self.anchor.components.set(OpacityComponent(opacity: 0.35)) }
            try? await Task.sleep(for: .seconds(duration * 0.3))
            if let self, self.generation == current { self.hide() }
        }
    }

    func hide() { generation += 1; pulse.stopAllAnimations(recursive: false); anchor.isEnabled = false }
}

@MainActor
private final class BurstSlot {
    let anchor = AnchorEntity(world: SIMD3<Float>.zero)
    private let mesh: MeshResource
    private var particles: [ModelEntity] = []
    private var generation = 0

    init(view: ARView, mesh: MeshResource) {
        self.mesh = mesh
        view.scene.addAnchor(anchor)
        anchor.isEnabled = false
    }

    func show(at point: SIMD3<Float>, count: Int, destroyed: Bool, color: UIColor) {
        generation += 1
        let current = generation
        while particles.count < count {
            let particle = ModelEntity()
            anchor.addChild(particle)
            particles.append(particle)
        }
        anchor.isEnabled = true
        for (index, particle) in particles.enumerated() {
            particle.stopAllAnimations(recursive: false)
            particle.isEnabled = index < count
            guard index < count else { continue }
            let angle = Float(index) * 2 * .pi / Float(count)
            let up: Float = index.isMultiple(of: 2) ? 0.6 : -0.3
            let direction = simd_normalize(SIMD3<Float>(cos(angle), up, sin(angle)))
            let size: Float = destroyed ? 0.022 : 0.009
            let initialScale = SIMD3<Float>(size, size * 0.55, size)
            particle.model = ModelComponent(mesh: mesh, materials: [UnlitMaterial(color: color)])
            particle.transform = Transform(scale: initialScale, rotation: simd_quatf(angle: 0, axis: [0, 1, 0]), translation: point)
            let destination = Transform(scale: initialScale * 0.2,
                rotation: simd_quatf(angle: angle, axis: [1, 0, 0]), translation: point + direction * (destroyed ? 0.24 : 0.08))
            particle.move(to: destination, relativeTo: anchor, duration: destroyed ? 0.32 : 0.18, timingFunction: .easeOut)
        }
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(destroyed ? 0.38 : 0.22))
            if let self, self.generation == current { self.hide() }
        }
    }

    func hide() {
        generation += 1
        for particle in particles { particle.stopAllAnimations(recursive: false) }
        anchor.isEnabled = false
    }
}
