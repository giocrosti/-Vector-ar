import Foundation
import simd

public enum Ballistics {
    /// Recover an omitted trigger only if its actual sphere precedes the first solid.
    public static func precedesSurface(entry: Float, surface: Float?) -> Bool {
        guard entry.isFinite, entry > 0 else { return false }
        return surface.map { entry < $0 } ?? true
    }

    public static func assistAngle(to offset: SIMD3<Float>, forward: SIMD3<Float>,
                                   degrees: Float, aiming: Bool) -> Float? {
        let distance = simd_length(offset)
        guard distance > 0.001, degrees > 0 else { return nil }
        let cosine = simd_dot(offset / distance, forward)
        let limit = degrees * (aiming ? 0.6 : 1) * min(1, 4 / distance)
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
