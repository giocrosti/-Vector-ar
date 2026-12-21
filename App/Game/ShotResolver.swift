import RealityKit
import simd
import VectorARCore

/// Adapts scene queries to the ballistics rules shared with the reticle.
@MainActor
struct ShotResolver {
    struct RayImpact {
        let direction: SIMD3<Float>
        let endpoint: SIMD3<Float>
        let contact: Ballistics.Contact

        var result: ShotResult {
            contact.targetID != nil ? .hit : contact.distance != nil ? .blocked : .miss
        }
    }

    struct Resolution {
        let rays: [RayImpact]
        let impacts: [ShotImpact]
        let probe: GameplayMetrics.ShotProbe

        var result: ShotResult {
            if !impacts.isEmpty { return .hit }
            return rays.contains { $0.result == .blocked } ? .blocked : .miss
        }
    }

    private let scene: RealityKit.Scene
    private let world: any WorldQueries
    private let tuning: GameplayTuning
    private let targets: [Ballistics.Target]
    private let targetIDs: [Entity.ID: Int]
    private let bullet: ShapeResource
    private static var cachedBullet: (radius: Float, shape: ShapeResource)?

    init(view: ARView, world: any WorldQueries, drones: [ActiveDrone], tuning: GameplayTuning) {
        scene = view.scene
        self.world = world
        self.tuning = tuning
        targets = drones.map {
            Ballistics.Target(id: $0.id, center: $0.hitbox.position(relativeTo: nil),
                              radius: $0.radius, visible: $0.visible)
        }
        targetIDs = Dictionary(uniqueKeysWithValues: drones.map { ($0.hitbox.id, $0.id) })
        if let cached = Self.cachedBullet, cached.radius == tuning.bulletRadius {
            bullet = cached.shape
        } else {
            let shape = ShapeResource.generateSphere(radius: tuning.bulletRadius)
            Self.cachedBullet = (tuning.bulletRadius, shape)
            bullet = shape
        }
    }

    func contact(origin: SIMD3<Float>, direction: SIMD3<Float>, range: Float,
                 probe: inout GameplayMetrics.ShotProbe) -> Ballistics.Contact {
        let surface = world.raycast(origin: origin, direction: direction, length: range)
        let identity = simd_quatf(angle: 0, axis: [0, 1, 0])
        let hits = scene.convexCast(convexShape: bullet, fromPosition: origin, fromOrientation: identity,
            toPosition: origin + direction * range, toOrientation: identity, query: .all,
            mask: ActiveDrone.targetGroup, relativeTo: nil)
        var distances: [Int: Float] = [:]
        for hit in hits {
            guard let id = targetIDs[hit.entity.id], hit.distance.isFinite, hit.distance >= 0 else { continue }
            distances[id] = min(distances[id] ?? .infinity, hit.distance)
        }
        return Ballistics.contact(origin: origin, direction: direction, range: range,
            targets: targets, castDistances: distances, surface: surface, tuning: tuning, probe: &probe)
    }

    func aimDirection(origin: SIMD3<Float>, forward: SIMD3<Float>, weapon: WeaponKind,
                      aiming: Bool) -> SIMD3<Float> {
        guard tuning.aimAssistDegrees > 0 else { return forward }
        var probe = GameplayMetrics.ShotProbe()
        let range = weapon.configuration.range
        if contact(origin: origin, direction: forward, range: range, probe: &probe).targetID != nil {
            return forward
        }
        var best = Float.infinity
        var direction = forward
        for target in targets where target.visible {
            let offset = target.center - origin
            guard simd_length(offset) <= range,
                  let angle = Ballistics.assistAngle(to: offset, forward: forward,
                    tuning: tuning, weapon: weapon, aiming: aiming), angle < best,
                  world.clear(origin, target.center) else { continue }
            best = angle
            direction = simd_normalize(offset)
        }
        return direction
    }

    func resolve(origin: SIMD3<Float>, forward: SIMD3<Float>, weapon: WeaponKind,
                 damage: Float, aiming: Bool, phase: Float, sample: Float) -> Resolution {
        let configuration = weapon.configuration
        let aim = aimDirection(origin: origin, forward: forward, weapon: weapon, aiming: aiming)
        let directions = Ballistics.rays(for: weapon, forward: aim, aiming: aiming, phase: phase, sample: sample)
        var rays: [RayImpact] = []
        var impacts: [ShotImpact] = []
        var probe = GameplayMetrics.ShotProbe()
        for direction in directions {
            let contact = contact(origin: origin, direction: direction, range: configuration.range, probe: &probe)
            let distance = contact.distance ?? configuration.range
            let end = origin + direction * distance
            rays.append(RayImpact(direction: direction, endpoint: end, contact: contact))
            if let id = contact.targetID {
                impacts.append(ShotImpact(targetID: id, damage: damage * configuration.damageMultiplier(at: distance),
                                          distance: distance))
            }
            guard configuration.blastRadius > 0, contact.distance != nil else { continue }
            for nearby in targets where nearby.id != contact.targetID && nearby.visible {
                let separation = simd_distance(nearby.center, end)
                guard separation <= configuration.blastRadius,
                      world.clear(end - direction * 0.025, nearby.center) else { continue }
                impacts.append(ShotImpact(targetID: nearby.id,
                    damage: damage * (1 - 0.5 * separation / configuration.blastRadius), distance: distance))
            }
        }
        return Resolution(rays: rays, impacts: impacts, probe: probe)
    }
}
