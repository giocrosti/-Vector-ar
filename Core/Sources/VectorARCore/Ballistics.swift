import Foundation
import simd

public enum Ballistics {
    public struct Target: Sendable {
        public let id: Int
        public let center: SIMD3<Float>
        public let radius: Float
        public let visible: Bool

        public init(id: Int, center: SIMD3<Float>, radius: Float, visible: Bool = true) {
            self.id = id
            self.center = center
            self.radius = radius
            self.visible = visible
        }
    }

    public struct Contact: Sendable, Equatable {
        public let targetID: Int?
        public let distance: Float?
        public let registration: String
    }

    /// Resolve a spherical sweep independently from the source of the collision observations.
    /// A target may touch a real surface within the configured distance tolerance.
    public static func contact(origin: SIMD3<Float>, direction: SIMD3<Float>, range: Float,
                               targets: [Target], castDistances: [Int: Float],
                               surface: Float?, tuning: GameplayTuning,
                               probe: inout GameplayMetrics.ShotProbe) -> Contact {
        var best: Target?
        var bestDistance = Float.infinity
        var registration = surface == nil ? "empty" : "surface"
        for target in targets {
            let entry = ArenaCollision.raySphere(origin: origin, direction: direction, center: target.center,
                radius: target.radius * tuning.hitboxScale + tuning.bulletRadius, maxDistance: range)
            if let entry { probe.observe(entry: entry, visible: target.visible, surface: surface) }
            guard target.visible, let distance = castDistances[target.id] ?? entry,
                  distance.isFinite, distance >= 0, distance <= range,
                  surface.map({ distance <= $0 + tuning.meshTolerance }) ?? true,
                  distance < bestDistance || (distance == bestDistance && target.id < (best?.id ?? Int.max))
            else { continue }
            best = target
            bestDistance = distance
            registration = castDistances[target.id] == nil ? "sphere" : "trigger"
        }
        return Contact(targetID: best?.id, distance: best == nil ? surface : bestDistance,
                       registration: registration)
    }

    /// Recover an omitted trigger only if its actual sphere precedes the first solid.
    public static func precedesSurface(entry: Float, surface: Float?) -> Bool {
        guard entry.isFinite, entry > 0 else { return false }
        return surface.map { entry < $0 } ?? true
    }

    public static func assistAngle(to offset: SIMD3<Float>, forward: SIMD3<Float>,
                                   tuning: GameplayTuning, weapon: WeaponKind, aiming: Bool) -> Float? {
        let distance = simd_length(offset)
        guard distance > 0.001, tuning.aimAssistDegrees > 0, tuning.assistRange > 0 else { return nil }
        let cosine = simd_dot(offset / distance, forward)
        let limit = tuning.aimAssistDegrees * (aiming ? tuning.adsAssistMultiplier : 1)
            * (weapon == .flux ? tuning.autoAssistMultiplier : 1)
            * min(1, tuning.assistRange / distance)
        let angle = acos(min(1, max(-1, cosine)))
        return angle <= limit * .pi / 180 ? angle : nil
    }

    public static func spread(_ forward: SIMD3<Float>, degrees: Float, phase: Float) -> SIMD3<Float> {
        let up: SIMD3<Float> = abs(forward.y) < 0.95 ? [0, 1, 0] : [1, 0, 0]
        let right = simd_normalize(simd_cross(forward, up))
        let tangent = right * cos(phase) + simd_cross(right, forward) * sin(phase)
        return simd_normalize(forward + tangent * tan(degrees * .pi / 180))
    }

    public static func rays(for weapon: WeaponKind, forward: SIMD3<Float>, aiming: Bool,
                            phase: Float, sample: Float) -> [SIMD3<Float>] {
        let arc = weapon.configuration.dispersionDegrees * (aiming ? 0.5 : 1)
        if weapon == .flux {
            return [spread(forward, degrees: arc * sqrt(max(0, min(1, sample))), phase: phase)]
        }
        guard weapon == .arc else { return [forward] }
        let count = weapon.configuration.pelletCount - 1
        return [forward] + (0..<count).map { index in
            spread(forward, degrees: arc, phase: phase + Float(index) * 2 * .pi / Float(count))
        }
    }
}
