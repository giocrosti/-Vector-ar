import RealityKit
import UIKit
import simd
import VectorARCore

/// Short-lived world-space effects, clipped by the physical shot query and the
/// RealityKit scene-understanding depth buffer. The pool is bounded.
@MainActor
final class GameEffects {
    private weak var view: ARView?
    private var anchors: [UUID: AnchorEntity] = [:]
    private var order: [UUID] = []

    func connect(_ view: ARView) { self.view = view }

    var reduced: Bool { GamePreferences.shared.reduceEffects || UIAccessibility.isReduceMotionEnabled }

    func beam(origin: SIMD3<Float>, direction: SIMD3<Float>, distance: Float, weapon: WeaponKind? = nil) {
        guard let view, distance.isFinite, distance > 0.19, simd_length_squared(direction) > 0.001 else { return }
        let axis = simd_normalize(direction)
        let start = origin + axis * 0.16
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
        let anchor = AnchorEntity(world: (start + end) * 0.5)
        let radius: Float = weapon == .nova ? 0.018 : 0.006
        let rotation = simd_quatf(from: SIMD3(0, 1, 0), to: axis)
        let core = ModelEntity(mesh: .generateCylinder(height: length, radius: radius), materials: [UnlitMaterial(color: color)])
        core.orientation = rotation
        anchor.addChild(core)
        if !reduced {
            var glow = UnlitMaterial(color: color)
            glow.blending = .transparent(opacity: .init(floatLiteral: 0.22))
            let halo = ModelEntity(mesh: .generateCylinder(height: length, radius: radius * 2.5), materials: [glow])
            halo.orientation = rotation
            anchor.addChild(halo)
        }
        view.scene.addAnchor(anchor)
        retain(anchor, duration: reduced ? 0.08 : 0.13)
    }

    func impact(at point: SIMD3<Float>, destroyed: Bool = false, blocked: Bool = false) {
        guard let view, !reduced, point.x.isFinite, point.y.isFinite, point.z.isFinite else { return }
        let anchor = AnchorEntity(world: point)
        view.scene.addAnchor(anchor)
        let count = destroyed ? 12 : 5
        let color: UIColor = blocked ? .systemOrange : .cyan
        for index in 0..<count {
            let angle = Float(index) * 2 * .pi / Float(count)
            let up: Float = index.isMultiple(of: 2) ? 0.6 : -0.3
            let axis = simd_normalize(SIMD3<Float>(cos(angle), up, sin(angle)))
            let size: Float = destroyed ? 0.022 : 0.009
            let particle = ModelEntity(mesh: .generateBox(size: [size, size * 0.55, size]), materials: [UnlitMaterial(color: color)])
            anchor.addChild(particle)
            let reach: Float = destroyed ? 0.24 : 0.08
            let destination = Transform(scale: SIMD3(repeating: 0.2), rotation: simd_quatf(angle: angle, axis: SIMD3(1, 0, 0)), translation: axis * reach)
            particle.move(to: destination, relativeTo: anchor, duration: destroyed ? 0.32 : 0.18, timingFunction: .easeOut)
        }
        retain(anchor, duration: destroyed ? 0.38 : 0.22)
    }

    func clear() {
        for anchor in anchors.values { anchor.removeFromParent() }
        anchors.removeAll(keepingCapacity: true)
        order.removeAll(keepingCapacity: true)
    }

    private func retain(_ anchor: AnchorEntity, duration: Double) {
        while order.count >= 12, let oldest = order.first { remove(oldest) }
        let id = UUID()
        anchors[id] = anchor
        order.append(id)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            self?.remove(id)
        }
    }

    private func remove(_ id: UUID) {
        anchors.removeValue(forKey: id)?.removeFromParent()
        order.removeAll { $0 == id }
    }
}
