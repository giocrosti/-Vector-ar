import Foundation

/// One tactical destination and, for Phantom, an optional intentional jump.
/// The caller checks world geometry before accepting a proposed move or jump.
public struct DroneTacticalIntent: Sendable, Equatable {
    public let goal: SIMD3<Float>
    public let slotChanged: Bool
    public let blinkTarget: SIMD3<Float>?
    public let recovering: Bool
}

/// Fixed-step tactical steering independent of AR presentation and collision APIs.
/// Position changes only when the caller commits a checked proposal.
public struct DroneSteering: Sendable {
    public static let slotCount = 12

    public let kind: DroneKind
    public private(set) var position: SIMD3<Float>
    public private(set) var velocity = SIMD3<Float>.zero
    public private(set) var acceleration = SIMD3<Float>.zero
    public private(set) var slot: Int?
    public private(set) var goal: SIMD3<Float>?
    public var isDodging: Bool { dodgeGoal != nil }

    public var maximumSpeed: Float {
        switch kind {
        case .scout: 2.5
        case .sentinel: 1.35
        case .titan: 0.85
        case .phantom: 2.15
        }
    }

    public var maximumAcceleration: Float {
        switch kind {
        case .scout: 7.5
        case .sentinel: 4
        case .titan: 2.3
        case .phantom: 6.5
        }
    }

    private let id: Int
    private let hoverPhase: Float
    private var randomState: UInt64
    private var elapsed: Float = 0
    private var slotRemaining: Float = 0
    private var aimedTime: Float = 0
    private var dodgeCooldown: Float = 0
    private var dodgeGoal: SIMD3<Float>?
    private var dodgeRemaining: Float = 0
    private var blinkCooldown: Float = 5
    private var stalledTime: Float = 0
    private var recoveryGoal: SIMD3<Float>?
    private var recoveryRemaining: Float = 0

    public init(kind: DroneKind, id: Int, position: SIMD3<Float>) {
        self.kind = kind
        self.id = id
        self.position = position
        randomState = UInt64(truncatingIfNeeded: id) &+ 0xD1B54A32D192ED03
        hoverPhase = Float(id % 19) * 0.719
    }

    /// Reserve a distinct sector of the player's tactical shell. The occupied
    /// set is supplied by the director and excludes this drone's current slot.
    public mutating func plan(
        deltaTime: Float, player: SIMD3<Float>, floorHeight: Float?,
        occupiedSlots: Set<Int>, aimedAt: Bool, wasHit: Bool, difficulty: Difficulty,
        attacking: Bool = false
    ) -> DroneTacticalIntent {
        guard player.isFinitePoint, position.isFinitePoint,
              deltaTime.isFinite, deltaTime > 0 else {
            return DroneTacticalIntent(goal: goal ?? position, slotChanged: false,
                                       blinkTarget: nil, recovering: recoveryGoal != nil)
        }
        let dt = min(0.05, deltaTime)
        elapsed += dt
        slotRemaining -= dt
        dodgeCooldown = max(0, dodgeCooldown - dt)
        blinkCooldown = max(0, blinkCooldown - dt)
        dodgeRemaining -= dt
        recoveryRemaining -= dt
        aimedTime = aimedAt ? aimedTime + dt : 0

        if let dodgeGoal, dodgeRemaining <= 0 || Self.length(dodgeGoal - position) < 0.10 {
            self.dodgeGoal = nil
        }
        if let recoveryGoal, recoveryRemaining <= 0 || Self.length(recoveryGoal - position) < 0.10 {
            self.recoveryGoal = nil
        }

        let intentionallyStill = attacking && kind == .sentinel
        if let goal, Self.length(goal - position) > 0.28,
           Self.length(velocity) < 0.05, !intentionallyStill {
            stalledTime += dt
        } else {
            stalledTime = 0
        }
        let needsRecovery = stalledTime >= 1.5
        if needsRecovery {
            stalledTime = 0
            dodgeGoal = nil
            recoveryGoal = position + SIMD3(0, 0.5, 0)
            recoveryRemaining = 1.2
        }

        let previousSlot = slot
        if slot == nil || needsRecovery || (slotRemaining <= 0 && !isDodging)
            || slot.map(occupiedSlots.contains) == true {
            let current = slot ?? Self.sector(for: position - player, fallback: id)
            let direction = randomUnit() < 0.5 ? -1 : 1
            let steps = randomUnit() < 0.7 ? 1 : 2
            let preferred = slot == nil ? current : current + direction * steps
            let alternatives = [0, direction, -direction, 2 * direction, -2 * direction,
                                3 * direction, -3 * direction, 4 * direction, -4 * direction,
                                5 * direction, -5 * direction, 6]
            let available = alternatives.map { Self.wrapped(preferred + $0) }
                .filter { !occupiedSlots.contains($0) }
            slot = available.first { $0 != previousSlot } ?? available.first ?? slot
            slotRemaining = 2 + randomUnit() * 2
        }
        let changedSlot = slot != previousSlot
        let sector = slot ?? Self.sector(for: position - player, fallback: id)
        let slotGoal = shellGoal(sector: sector, player: player, floorHeight: floorHeight)

        var blinkTarget: SIMD3<Float>?
        if (wasHit || aimedTime >= 0.6) && dodgeCooldown == 0 && recoveryGoal == nil {
            aimedTime = 0
            dodgeCooldown = 1.3
            if randomUnit() < dodgeProbability(difficulty) {
                let radial = Self.horizontalDirection(position - player, fallback: sector)
                let side = SIMD3<Float>(-radial.z, 0, radial.x) * (randomUnit() < 0.5 ? -1 : 1)
                let distance = 0.6 + randomUnit() * 0.4
                dodgeGoal = position + side * distance
                dodgeRemaining = 1.15
                if kind == .phantom && blinkCooldown <= 0 {
                    blinkTarget = position + side * 1.45
                    blinkCooldown = 6 + randomUnit() * 3
                }
            }
        }
        if kind == .phantom, changedSlot, previousSlot != nil,
           blinkCooldown <= 0, recoveryGoal == nil, !isDodging {
            blinkTarget = slotGoal
            blinkCooldown = 6 + randomUnit() * 3
        }

        let hover = 0.027 * sin(elapsed * 2.7 + hoverPhase)
            + 0.011 * sin(elapsed * 4.1 + hoverPhase * 0.7)
        let target = recoveryGoal ?? dodgeGoal ?? (slotGoal + SIMD3(0, hover, 0))
        goal = target
        return DroneTacticalIntent(goal: target, slotChanged: changedSlot,
                                   blinkTarget: blinkTarget, recovering: recoveryGoal != nil)
    }

    /// Acceleration-limited arrive steering, obstacle repulsion and local
    /// separation. Avoidance is a desired corrective velocity in meters/sec.
    public func proposedPosition(
        towards target: SIMD3<Float>, deltaTime: Float, speedMultiplier: Float = 1,
        accelerationMultiplier: Float = 1, avoidance: SIMD3<Float> = .zero,
        otherDrones: [DroneObstacle] = [], attacking: Bool = false
    ) -> SIMD3<Float> {
        guard position.isFinitePoint, target.isFinitePoint, velocity.isFinitePoint,
              deltaTime.isFinite, deltaTime > 0,
              speedMultiplier.isFinite, speedMultiplier >= 0,
              accelerationMultiplier.isFinite, accelerationMultiplier > 0,
              avoidance.isFinitePoint,
              otherDrones.allSatisfy({ $0.center.isFinitePoint && $0.radius.isFinite && $0.radius > 0 })
        else { return position }

        let dt = min(deltaTime, 0.05)
        let speed = maximumSpeed * speedMultiplier
        let limit = maximumAcceleration * accelerationMultiplier
        let offset = target - position
        let distance = Self.length(offset)
        let attackFactor: Float
        if attacking && !isDodging && recoveryGoal == nil {
            switch kind {
            case .scout: attackFactor = 0.70
            case .sentinel: attackFactor = 0
            case .titan: attackFactor = 0.50
            case .phantom: attackFactor = 0.80
            }
        } else {
            attackFactor = 1
        }
        // A linear arrival law with a physical braking cap avoids overshoot
        // while allowing steering to continue through intermediate targets.
        let approachSpeed = min(speed * attackFactor, distance * 3.2, (2 * limit * distance).squareRoot())
        var desired = distance > 0.0001 ? offset * (approachSpeed / distance) : .zero
        desired += avoidance

        let radius = kind.configuration.radius
        for obstacle in otherDrones {
            let offset = position - obstacle.center
            let distance = Self.length(offset)
            let spacing = radius + obstacle.radius + 0.45
            guard distance < spacing else { continue }
            let away = distance > 0.0001 ? offset / distance : Self.horizontalDirection(.zero, fallback: id)
            desired += away * (speed * min(1.5, (spacing - distance) / 0.45))
        }
        desired = Self.limited(desired, magnitude: speed)
        let nextVelocity = velocity + Self.limited(desired - velocity, magnitude: limit * dt)
        var displacement = nextVelocity * dt

        // Share remaining separation along the line of centers. This remains
        // safe even when the other drone also approaches during this step, and
        // allows outward movement if bodies are already touching.
        var allowedScale: Float = 1
        for obstacle in otherDrones {
            let relative = obstacle.center - position
            let distance = Self.length(relative)
            guard distance > 0.0001 else { continue }
            let approach = Self.dot(displacement, relative) / distance
            guard approach > 0 else { continue }
            let available = max(0, (distance - radius - obstacle.radius - 0.00001) * 0.5)
            allowedScale = min(allowedScale, available / approach)
        }
        displacement *= allowedScale
        let result = position + displacement
        return result.isFinitePoint ? result : position
    }

    /// Commit only the actual, geometry-checked position for this step.
    public mutating func commit(to point: SIMD3<Float>, deltaTime: Float) {
        guard point.isFinitePoint, deltaTime.isFinite, deltaTime > 0 else { return }
        let dt = min(deltaTime, 0.05)
        let nextVelocity = (point - position) / dt
        acceleration = (nextVelocity - velocity) / dt
        position = point
        velocity = nextVelocity
    }

    /// Apply a deliberate Phantom jump after collision and animation approval.
    public mutating func teleport(to point: SIMD3<Float>) {
        guard kind == .phantom, point.isFinitePoint else { return }
        position = point
        velocity = .zero
        acceleration = .zero
        dodgeGoal = nil
        recoveryGoal = nil
        stalledTime = 0
    }

    /// Distributed entry candidates between four and seven metres from the
    /// player, including the sides and rear. The world validates each sphere.
    public static func spawnCandidates(player: SIMD3<Float>, forward: SIMD3<Float>,
                                       floorHeight: Float?, seed: Int) -> [SIMD3<Float>] {
        guard player.isFinitePoint, forward.isFinitePoint else { return [] }
        let direction = horizontalDirection(forward, fallback: seed)
        let bearing = atan2(direction.z, direction.x)
        let start = wrapped(seed)
        var result: [SIMD3<Float>] = []
        for ring in 0..<3 {
            for index in 0..<slotCount {
                let angle = bearing + Float(wrapped(start + index * 5)) * 2 * .pi / Float(slotCount)
                let distance = 4 + Float((start + index + ring) % 3) * 1.5
                let height = Float((start + index * 2) % 3) * 0.4
                let y = floorHeight.flatMap { $0.isFinite ? $0 : nil }.map { $0 + 0.55 + height }
                    ?? (player.y - 0.3 + height)
                result.append(SIMD3(player.x + cos(angle) * distance, y, player.z + sin(angle) * distance))
            }
        }
        return result
    }

    private func shellGoal(sector: Int, player: SIMD3<Float>, floorHeight: Float?) -> SIMD3<Float> {
        let radius: Float
        switch kind {
        case .scout: radius = 3.7
        case .sentinel: radius = 4.6
        case .titan: radius = 2.8
        case .phantom: radius = 5.2
        }
        let angle = Float(sector) * 2 * .pi / Float(Self.slotCount)
        let radial = Self.horizontalDirection(position - player, fallback: sector)
        let bearing = atan2(radial.z, radial.x)
        // Follow a short chord around the shell even if a distant sector was
        // assigned. Long chords through the player are never tactical goals.
        let turn = atan2(sin(angle - bearing), cos(angle - bearing))
        let waypointAngle = bearing + min(.pi / 3, max(-.pi / 3, turn))
        let height = Float((sector + 2) % 4) * 0.28
        let y = floorHeight.flatMap { $0.isFinite ? $0 : nil }.map { $0 + 0.58 + height }
            ?? (player.y - 0.25 + height)
        return SIMD3(player.x + cos(waypointAngle) * radius, y, player.z + sin(waypointAngle) * radius)
    }

    private func dodgeProbability(_ difficulty: Difficulty) -> Float {
        let base: Float
        switch kind {
        case .scout: base = 0.82
        case .sentinel: base = 0.35
        case .titan: base = 0.12
        case .phantom: base = 0.90
        }
        let scale: Float
        switch difficulty {
        case .easy: scale = 0.65
        case .normal: scale = 1
        case .hard: scale = 1.15
        case .expert: scale = 1.3
        }
        return min(0.98, base * scale)
    }

    private mutating func randomUnit() -> Float {
        randomState = randomState &* 6364136223846793005 &+ 1442695040888963407
        return Float(randomState >> 40) / 16_777_216
    }

    private static func wrapped(_ slot: Int) -> Int {
        (slot % slotCount + slotCount) % slotCount
    }

    private static func sector(for offset: SIMD3<Float>, fallback: Int) -> Int {
        let horizontal = SIMD3<Float>(offset.x, 0, offset.z)
        guard length(horizontal) > 0.0001 else { return wrapped(fallback) }
        let angle = atan2(horizontal.z, horizontal.x)
        return wrapped(Int((angle / (2 * .pi) * Float(slotCount)).rounded()))
    }

    private static func horizontalDirection(_ offset: SIMD3<Float>, fallback: Int) -> SIMD3<Float> {
        let horizontal = SIMD3<Float>(offset.x, 0, offset.z)
        let distance = length(horizontal)
        if distance > 0.0001 { return horizontal / distance }
        let angle = Float(wrapped(fallback)) * 2 * .pi / Float(slotCount)
        return SIMD3(cos(angle), 0, sin(angle))
    }

    private static func dot(_ a: SIMD3<Float>, _ b: SIMD3<Float>) -> Float {
        a.x * b.x + a.y * b.y + a.z * b.z
    }

    private static func length(_ value: SIMD3<Float>) -> Float { dot(value, value).squareRoot() }

    private static func limited(_ value: SIMD3<Float>, magnitude: Float) -> SIMD3<Float> {
        let distance = length(value)
        return distance > magnitude && distance > 0 ? value * (magnitude / distance) : value
    }
}
