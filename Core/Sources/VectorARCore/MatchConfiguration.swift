public enum GameMode: String, CaseIterable, Codable, Sendable {
    case training, survival, timeAttack

    public var label: String {
        switch self {
        case .training: "Allenamento"
        case .survival: "Sopravvivenza"
        case .timeAttack: "Time Attack"
        }
    }
}

public enum TrainingTarget: String, CaseIterable, Codable, Sendable {
    case staticTarget, moving

    public var label: String {
        switch self {
        case .staticTarget: "Statici"
        case .moving: "Mobili"
        }
    }
}

public enum Difficulty: String, CaseIterable, Codable, Sendable {
    case easy, normal, hard, expert

    public var label: String {
        switch self {
        case .easy: "Facile"
        case .normal: "Normale"
        case .hard: "Difficile"
        case .expert: "Estrema"
        }
    }

    public var healthMultiplier: Float {
        switch self {
        case .easy: 0.75
        case .normal: 1
        case .hard: 1.25
        case .expert: 1.5
        }
    }

    public var speedMultiplier: Float {
        switch self {
        case .easy: 0.75
        case .normal: 1
        case .hard: 1.15
        case .expert: 1.3
        }
    }

    public var attackMultiplier: Float {
        switch self {
        case .easy: 0.6
        case .normal: 1
        case .hard: 1.25
        case .expert: 1.5
        }
    }
}

public enum DroneKind: String, CaseIterable, Codable, Sendable {
    case scout, sentinel, titan, phantom

    public var label: String {
        switch self {
        case .scout: "Scout"
        case .sentinel: "Sentinel"
        case .titan: "Titan"
        case .phantom: "Phantom"
        }
    }

    public var configuration: DroneConfiguration {
        switch self {
        case .scout:
            DroneConfiguration(health: 65, shield: 0, radius: 0.20, speed: 1, attackDamage: 6, score: 100)
        case .sentinel:
            DroneConfiguration(health: 100, shield: 15, radius: 0.25, speed: 0.82, attackDamage: 10, score: 150)
        case .titan:
            DroneConfiguration(health: 170, shield: 75, radius: 0.33, speed: 0.55, attackDamage: 16, score: 250)
        case .phantom:
            DroneConfiguration(health: 80, shield: 10, radius: 0.22, speed: 1.2, attackDamage: 12, score: 200)
        }
    }
}

public struct DroneConfiguration: Sendable, Equatable {
    public let health: Float
    public let shield: Float
    /// Radius in meters and speed relative to the tactical movement speed.
    public let radius: Float
    public let speed: Float
    public let attackDamage: Float
    public let score: Int
}

public enum WeaponKind: String, CaseIterable, Codable, Sendable {
    case pulse, flux, nova, arc

    public var label: String {
        switch self {
        case .pulse: "Pulse"
        case .flux: "Flux"
        case .nova: "Nova"
        case .arc: "Arc"
        }
    }

    public var configuration: WeaponConfiguration {
        switch self {
        case .pulse:
            WeaponConfiguration(damage: 25, magazineCapacity: 16, shotsPerSecond: 4, reloadDuration: 1.3, range: 30)
        case .flux:
            WeaponConfiguration(damage: 12, magazineCapacity: 40, shotsPerSecond: 9, reloadDuration: 1.8,
                                heatPerShot: 6, heatRecoveryPerSecond: 28, range: 20, dispersionDegrees: 1.5)
        case .nova:
            WeaponConfiguration(damage: 90, magazineCapacity: 5, shotsPerSecond: 1, reloadDuration: 2,
                                chargeDuration: 0.7, range: 30, blastRadius: 1)
        case .arc:
            WeaponConfiguration(damage: 14, magazineCapacity: 6, shotsPerSecond: 1.4, reloadDuration: 1.5,
                                range: 8, dispersionDegrees: 8, pelletCount: 7, damageFalloffStart: 4)
        }
    }
}

public struct WeaponConfiguration: Sendable, Equatable {
    public let damage: Float
    public let magazineCapacity: Int
    public let shotsPerSecond: Float
    public let reloadDuration: Float
    public let heatPerShot: Float
    public let heatRecoveryPerSecond: Float
    public let chargeDuration: Float
    public let range: Float
    public let dispersionDegrees: Float
    public let pelletCount: Int
    public let blastRadius: Float
    public let damageFalloffStart: Float?

    /// Energy is derived for displays retained from earlier versions.
    public var energyCost: Float { 100 / Float(magazineCapacity) }

    init(damage: Float, magazineCapacity: Int, shotsPerSecond: Float, reloadDuration: Float,
         heatPerShot: Float = 0, heatRecoveryPerSecond: Float = 0, chargeDuration: Float = 0,
         range: Float, dispersionDegrees: Float = 0, pelletCount: Int = 1,
         blastRadius: Float = 0, damageFalloffStart: Float? = nil) {
        self.damage = damage
        self.magazineCapacity = magazineCapacity
        self.shotsPerSecond = shotsPerSecond
        self.reloadDuration = reloadDuration
        self.heatPerShot = heatPerShot
        self.heatRecoveryPerSecond = heatRecoveryPerSecond
        self.chargeDuration = chargeDuration
        self.range = range
        self.dispersionDegrees = dispersionDegrees
        self.pelletCount = pelletCount
        self.blastRadius = blastRadius
        self.damageFalloffStart = damageFalloffStart
    }

    public func damageMultiplier(at distance: Float) -> Float {
        guard distance.isFinite, distance >= 0, distance <= range else { return 0 }
        guard let start = damageFalloffStart, distance > start else { return 1 }
        return 1 - 0.65 * (distance - start) / (range - start)
    }
}

public enum BonusKind: String, CaseIterable, Codable, Sendable {
    case shield, energyRecharge, slow, disable, scoreMultiplier

    public var label: String {
        switch self {
        case .shield: "Scudo temporaneo"
        case .energyRecharge: "Ricarica energetica"
        case .slow: "Rallentamento"
        case .disable: "Impulso disabilitante"
        case .scoreMultiplier: "Moltiplicatore punti"
        }
    }

    public var duration: Float {
        switch self {
        case .shield: 8
        case .energyRecharge: 0
        case .slow: 6
        case .disable: 4
        case .scoreMultiplier: 10
        }
    }
}

public struct MatchConfiguration: Codable, Sendable, Equatable {
    public var mode: GameMode
    public var difficulty: Difficulty
    public var weapon: WeaponKind
    public var trainingTarget: TrainingTarget
    public var unlimitedTraining: Bool
    public var timeLimit: Int

    public init(mode: GameMode = .training, difficulty: Difficulty = .normal, weapon: WeaponKind = .pulse,
                trainingTarget: TrainingTarget = .moving, unlimitedTraining: Bool = true, timeLimit: Int = 60) {
        self.mode = mode
        self.difficulty = difficulty
        self.weapon = weapon
        self.trainingTarget = trainingTarget
        self.unlimitedTraining = unlimitedTraining
        self.timeLimit = timeLimit
    }
}
