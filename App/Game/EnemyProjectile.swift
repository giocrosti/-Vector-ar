import Foundation
import RealityKit
import UIKit
import simd
import VectorARCore

enum ProjectileStepResult {
    case flying, hit, blocked, expired
}

/// A fixed-direction enemy bolt. Each frame sweeps to the nearest surface.
@MainActor
final class EnemyProjectile {
    let id: Int
    let damage: Float
    let anchor: AnchorEntity
    private let visual: Entity
    private var flight: ProjectileFlight
    var position: SIMD3<Float> { flight.position }
    var direction: SIMD3<Float> { flight.direction }
    var radius: Float { flight.radius }
    var remainingDistance: Float { flight.remainingDistance }

    init?(id: Int, origin: SIMD3<Float>, direction: SIMD3<Float>, speed: Float,
          maxDistance: Float, damage: Float, view: ARView) {
        guard let flight = ProjectileFlight(origin: origin, direction: direction, speed: speed,
                                           maxDistance: maxDistance, radius: 0.035) else { return nil }
        self.id = id
        self.damage = damage
        self.flight = flight
        anchor = AnchorEntity(world: origin)
        visual = Self.makeVisual()
        visual.orientation = simd_quatf(from: SIMD3(0, 0, -1), to: flight.direction)
        visual.isEnabled = false
        anchor.addChild(visual)
        view.scene.addAnchor(anchor)
    }

    func step(deltaTime: Float, playerFrom: SIMD3<Float>, playerTo: SIMD3<Float>, world: any WorldQueries) -> ProjectileStepResult {
        let start = position
        guard let proposed = flight.nextPosition(deltaTime: deltaTime) else { return .expired }
        let length = simd_distance(start, proposed)
        guard length > 0.000001 else { return .expired }
        let wall = world.raycast(origin: start, direction: direction, length: length)
        let fraction = min(1, (wall ?? length) / length)
        let next = start + (proposed - start) * fraction
        let hit = ProjectileCollision.intersectsPlayer(from: start, to: next, projectileRadius: radius,
            playerFrom: playerFrom, playerTo: playerFrom + (playerTo - playerFrom) * fraction, playerRadius: 0.22)
        guard flight.advance(to: next) else { return .blocked }
        visual.setPosition(position, relativeTo: nil)
        visual.isEnabled = true
        if hit { return .hit }
        if wall != nil { return .blocked }
        return flight.isFinished ? .expired : .flying
    }

    func remove() { anchor.removeFromParent() }

    private static func makeVisual() -> Entity {
        let root = Entity()
        let orange = UIColor(red: 1, green: 0.24, blue: 0.035, alpha: 1)
        let shell = ModelEntity(mesh: .generateSphere(radius: 0.044), materials: [UnlitMaterial(color: orange)])
        root.addChild(shell)
        let core = ModelEntity(mesh: .generateSphere(radius: 0.027), materials: [UnlitMaterial(color: UIColor(red: 1, green: 0.85, blue: 0.35, alpha: 1))])
        core.position = [0, 0, -0.024]
        root.addChild(core)
        var glow = UnlitMaterial(color: orange)
        glow.blending = .transparent(opacity: .init(floatLiteral: 0.4))
        root.addChild(ModelEntity(mesh: .generateSphere(radius: 0.064), materials: [glow]))
        let tail = ModelEntity(mesh: .generateCylinder(height: 0.20, radius: 0.017), materials: [UnlitMaterial(color: orange)])
        tail.position = [0, 0, 0.13]
        tail.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
        root.addChild(tail)
        return root
    }
}
