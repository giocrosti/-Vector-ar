import Foundation
import RealityKit
import UIKit
import simd
import VectorARCore

enum ProjectileStepResult {
    case flying, hit, blocked, expired
}

/// A fixed-direction enemy bolt. Only a previously certified segment may be traversed.
@MainActor
final class EnemyProjectile {
    let id: Int
    let damage: Float
    let anchor: AnchorEntity
    private let visual: Entity
    private var flight: ProjectileFlight
    private let expiresAt: Double
    private(set) var approvedEnd: SIMD3<Float>
    private(set) var blockedAtEnd = false
    var isPlanning = false

    var position: SIMD3<Float> { flight.position }
    var direction: SIMD3<Float> { flight.direction }
    var radius: Float { flight.radius }
    var remainingDistance: Float { flight.remainingDistance }
    var approvedDistance: Float { simd_distance(position, approvedEnd) }

    init?(id: Int, origin: SIMD3<Float>, direction: SIMD3<Float>, speed: Float,
          maxDistance: Float, damage: Float, view: ARView) {
        guard let flight = ProjectileFlight(origin: origin, direction: direction, speed: speed,
                                           maxDistance: maxDistance, radius: 0.035) else { return nil }
        self.id = id
        self.damage = damage
        self.flight = flight
        expiresAt = ProcessInfo.processInfo.systemUptime + Double(maxDistance / speed) + 2
        approvedEnd = origin
        anchor = AnchorEntity(world: origin)
        visual = Self.makeVisual()
        visual.orientation = simd_quatf(from: SIMD3(0, 0, -1), to: flight.direction)
        visual.isEnabled = false
        anchor.addChild(visual)
        view.scene.addAnchor(anchor)
    }

    func approve(from: SIMD3<Float>, requestedDistance: Float, allowedDistance: Float) {
        isPlanning = false
        guard !blockedAtEnd, simd_distance(from, approvedEnd) < 0.005 else { return }
        let distance = min(requestedDistance, max(0, allowedDistance))
        approvedEnd = from + direction * distance
        if distance < requestedDistance - 0.003 { blockedAtEnd = true }
    }

    func step(deltaTime: Float, playerFrom: SIMD3<Float>, playerTo: SIMD3<Float>) -> ProjectileStepResult {
        if flight.isFinished || flight.remainingDistance <= 0.0001 || ProcessInfo.processInfo.systemUptime > expiresAt { return .expired }
        let start = position
        guard approvedDistance > 0.0001 else { return blockedAtEnd ? .blocked : .flying }
        guard let proposed = flight.nextPosition(deltaTime: deltaTime) else { return .expired }
        let plannedDistance = simd_distance(start, proposed)
        guard plannedDistance > 0.000001 else { return .flying }
        let travel = min(plannedDistance, approvedDistance)
        let next = start + direction * travel
        let fraction = min(1, travel / plannedDistance)
        let playerEnd = playerFrom + (playerTo - playerFrom) * fraction
        let hit = ProjectileCollision.intersectsPlayer(from: start, to: next, projectileRadius: radius,
            playerFrom: playerFrom, playerTo: playerEnd, playerRadius: 0.18)
        guard flight.advance(to: next) else { return .blocked }
        visual.setPosition(position, relativeTo: nil)
        visual.isEnabled = true
        if hit { return .hit }
        if blockedAtEnd && approvedDistance < 0.003 { return .blocked }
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
