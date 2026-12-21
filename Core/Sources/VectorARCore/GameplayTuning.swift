/// Adjustable gameplay parameters, independent of persistence and rendering.
public struct WeaponTuning: Codable, Sendable, Equatable {
    public static let damageRange: ClosedRange<Float> = 1...200
    public static let fireRateRange: ClosedRange<Float> = 0.5...20
    public static let magazineRange: ClosedRange<Int> = 1...80

    public var damage: Float
    public var shotsPerSecond: Float
    public var magazineCapacity: Int

    public init(damage: Float, shotsPerSecond: Float, magazineCapacity: Int) {
        self.damage = damage
        self.shotsPerSecond = shotsPerSecond
        self.magazineCapacity = magazineCapacity
    }

    fileprivate func validated(fallback: Self) -> Self {
        Self(damage: bounded(damage, Self.damageRange, fallback: fallback.damage),
             shotsPerSecond: bounded(shotsPerSecond, Self.fireRateRange, fallback: fallback.shotsPerSecond),
             magazineCapacity: min(Self.magazineRange.upperBound, max(Self.magazineRange.lowerBound, magazineCapacity)))
    }
}

public struct GameplayTuning: Codable, Sendable, Equatable {
    public static let movementMultiplierRange: ClosedRange<Float> = 0.25...3
    public static let enemyFireRateRange: ClosedRange<Float> = 0.25...3
    public static let projectileSpeedRange: ClosedRange<Float> = 0.25...3
    public static let enemyAimErrorRange: ClosedRange<Float> = 0...12
    public static let aimAssistRange: ClosedRange<Float> = 0...12
    public static let activeDronesRange: ClosedRange<Int> = 1...4

    public var droneSpeedMultiplier: Float = 1
    public var droneAccelerationMultiplier: Float = 1
    public var enemyFireRateMultiplier: Float = 1
    public var enemyProjectileSpeedMultiplier: Float = 1
    /// Angular error in degrees at normal difficulty.
    public var enemyAimErrorDegrees: Float = 2.5
    public var maxSimultaneousAttackers: Int = 2
    public var aimAssistDegrees: Float = 6
    private var controls: [String: Float]?

    public subscript(_ key: TuningControl) -> Float {
        get {
            let spec = key.spec
            return bounded(controls?[key.rawValue] ?? spec.initial, spec.range, fallback: spec.initial)
        }
        set {
            if controls == nil { controls = [:] }
            controls?[key.rawValue] = bounded(newValue, key.spec.range, fallback: key.spec.initial)
        }
    }
    public var maxActiveDrones: Int = 4

    public var pulse = WeaponTuning(damage: 25, shotsPerSecond: 4, magazineCapacity: 16)
    public var flux = WeaponTuning(damage: 12, shotsPerSecond: 9, magazineCapacity: 40)
    public var nova = WeaponTuning(damage: 90, shotsPerSecond: 1, magazineCapacity: 5)
    public var arc = WeaponTuning(damage: 14, shotsPerSecond: 1.4, magazineCapacity: 6)

    public var hitboxScale: Float { get { self[.hitboxScale] } set { self[.hitboxScale] = newValue } }
    public var meshTolerance: Float { get { self[.meshTolerance] } set { self[.meshTolerance] = newValue } }
    public var bulletRadius: Float { get { self[.bulletRadius] } set { self[.bulletRadius] = newValue } }
    public var assistRange: Float { get { self[.assistRange] } set { self[.assistRange] = newValue } }
    public var adsAssistMultiplier: Float { get { self[.adsAssistMultiplier] } set { self[.adsAssistMultiplier] = newValue } }
    public var autoAssistMultiplier: Float { get { self[.autoAssistMultiplier] } set { self[.autoAssistMultiplier] = newValue } }
    public var phantomOpacity: Float { get { self[.phantomOpacity] } set { self[.phantomOpacity] = newValue } }
    public init() {}

    public func weapon(_ kind: WeaponKind) -> WeaponTuning {
        switch kind {
        case .pulse: pulse
        case .flux: flux
        case .nova: nova
        case .arc: arc
        }
    }

    public mutating func setWeapon(_ value: WeaponTuning, for kind: WeaponKind) {
        switch kind {
        case .pulse: pulse = value
        case .flux: flux = value
        case .nova: nova = value
        case .arc: arc = value
        }
    }

    /// The attack director runs at 60 Hz. Do not copy and validate every
    /// control or weapon for each step.
    func validatedEnemyFire() -> Self {
        var result = self
        let defaults = Self()
        result.enemyFireRateMultiplier = bounded(enemyFireRateMultiplier, Self.enemyFireRateRange, fallback: defaults.enemyFireRateMultiplier)
        result.enemyProjectileSpeedMultiplier = bounded(enemyProjectileSpeedMultiplier, Self.projectileSpeedRange, fallback: defaults.enemyProjectileSpeedMultiplier)
        result.enemyAimErrorDegrees = bounded(enemyAimErrorDegrees, Self.enemyAimErrorRange, fallback: defaults.enemyAimErrorDegrees)
        result.maxActiveDrones = min(Self.activeDronesRange.upperBound, max(Self.activeDronesRange.lowerBound, maxActiveDrones))
        result.maxSimultaneousAttackers = min(result.maxActiveDrones, max(1, maxSimultaneousAttackers))
        return result
    }

    /// Applies bounds before settings are persisted or used in the simulation.
    public func validated() -> Self {
        let defaults = Self()
        var result = validatedEnemyFire()
        for key in TuningControl.allCases where controls?[key.rawValue] != nil { result[key] = self[key] }
        result.droneSpeedMultiplier = bounded(droneSpeedMultiplier, Self.movementMultiplierRange, fallback: defaults.droneSpeedMultiplier)
        result.droneAccelerationMultiplier = bounded(droneAccelerationMultiplier, Self.movementMultiplierRange, fallback: defaults.droneAccelerationMultiplier)
        result.aimAssistDegrees = bounded(aimAssistDegrees, Self.aimAssistRange, fallback: defaults.aimAssistDegrees)
        for kind in WeaponKind.allCases {
            result.setWeapon(weapon(kind).validated(fallback: defaults.weapon(kind)), for: kind)
        }
        return result
    }
}

private func bounded(_ value: Float, _ range: ClosedRange<Float>, fallback: Float) -> Float {
    guard value.isFinite else { return fallback }
    return min(range.upperBound, max(range.lowerBound, value))
}
