public struct DroneObstacle: Sendable, Equatable {
    public let center: SIMD3<Float>
    public let radius: Float

    public init(center: SIMD3<Float>, radius: Float) {
        self.center = center
        self.radius = radius
    }
}

/// Kinematic steering toward a waypoint. The caller must certify each proposal
/// against the latest arena geometry and stop the motion if that check fails.
public struct DroneMotion: Sendable {
    private typealias Vector = SIMD3<Double>
    private var velocity = Vector.zero

    public init() {}

    public mutating func stop() { velocity = .zero }

    public mutating func proposedPosition(
        from: SIMD3<Float>, towards: SIMD3<Float>, deltaTime: Float, speed: Float,
        acceleration: Float, radius: Float, otherDrones: [DroneObstacle]
    ) -> SIMD3<Float> {
        guard from.isFinitePoint, towards.isFinitePoint, deltaTime.isFinite, deltaTime > 0,
              speed.isFinite, speed >= 0, acceleration.isFinite, acceleration > 0,
              radius.isFinite, radius > 0 else { stop(); return from }

        let origin = Vector(from)
        let offset = Vector(towards) - origin
        let distance = Self.length(offset)
        guard distance > 0 else { stop(); return from }
        let dt = Double(deltaTime)
        let a = Double(acceleration)
        let direction = offset / distance
        // The stopping distance v²/(2a) sets a lower speed near the waypoint.
        let desired = direction * min(Double(speed), (2 * a * distance).squareRoot())
        let change = desired - velocity
        let changeLength = Self.length(change)
        let previousVelocity = velocity
        if changeLength > a * dt {
            velocity += change * ((a * dt) / changeLength)
        } else {
            velocity = desired
        }

        let step = (previousVelocity + velocity) * (0.5 * dt)
        let arrived = Self.dot(step, direction) >= distance
        let candidate = arrived ? towards : SIMD3<Float>(origin + step)
        guard candidate.isFinitePoint else { stop(); return from }
        let displacement = Vector(candidate) - origin

        // Reserve half the available separation along the line of centers for
        // each body. This keeps simultaneous converging moves safe as well as
        // moves against stationary bodies, including large single steps.
        for obstacle in otherDrones {
            guard obstacle.center.isFinitePoint, obstacle.radius.isFinite, obstacle.radius > 0 else {
                stop(); return from
            }
            let separation = Vector(obstacle.center) - origin
            let initialDistance = Self.length(separation)
            let required = Double(radius) + Double(obstacle.radius) + 0.00001
            guard initialDistance > required,
                  Self.dot(displacement, separation) / initialDistance < (initialDistance - required) * 0.5 else {
                stop(); return from
            }
        }
        if arrived { stop() }
        return candidate
    }

    private static func dot(_ a: Vector, _ b: Vector) -> Double {
        a.x * b.x + a.y * b.y + a.z * b.z
    }

    private static func length(_ vector: Vector) -> Double {
        dot(vector, vector).squareRoot()
    }
}
