public struct MatchStatistics: Codable, Sendable, Equatable {
    public internal(set) var score = 0
    public internal(set) var shots = 0
    public internal(set) var hits = 0
    public internal(set) var kills = 0
    public internal(set) var elapsed: Float = 0
    public internal(set) var combo = 0
    public internal(set) var bestStreak = 0

    public init() {}

    public var precision: Float { shots == 0 ? 0 : Float(hits) / Float(shots) }
}

public enum MatchEndReason: String, Codable, Sendable {
    case stopped, timeExpired, defeated

    public var label: String {
        switch self {
        case .stopped: "Partita terminata"
        case .timeExpired: "Tempo scaduto"
        case .defeated: "Energia vitale esaurita"
        }
    }
}

public struct MatchResult: Codable, Sendable, Equatable {
    public let configuration: MatchConfiguration
    public let stats: MatchStatistics
    public let reason: MatchEndReason
    public let wave: Int
}

public struct MatchDrone: Sendable, Equatable {
    public let id: Int
    public let kind: DroneKind
    public let isBoss: Bool
    public let maxHealth: Float
    public let maxShield: Float
    public internal(set) var health: Float
    public internal(set) var shield: Float
    public let radius: Float
    public let speed: Float
    public let attackDamage: Float
    public let score: Int

    fileprivate init(id: Int, kind: DroneKind, isBoss: Bool, difficulty: Difficulty, wave: Int) {
        let profile = kind.configuration
        let progression = 1 + Float(min(wave - 1, 25)) * 0.06
        let bossMultiplier: Float = isBoss ? 1.8 : 1
        self.id = id
        self.kind = kind
        self.isBoss = isBoss
        maxHealth = profile.health * difficulty.healthMultiplier * progression * bossMultiplier
        maxShield = profile.shield * difficulty.healthMultiplier * progression * bossMultiplier
        health = maxHealth
        shield = maxShield
        radius = profile.radius
        speed = profile.speed * difficulty.speedMultiplier * (1 + Float(min(wave - 1, 10)) * 0.025)
        attackDamage = profile.attackDamage * difficulty.attackMultiplier * progression * bossMultiplier
        score = isBoss ? profile.score * 3 : profile.score
    }
}

public enum ShotResolution: Sendable, Equatable {
    case hit, destroyed, blocked, miss
}

/// Owns the match clock, equipment, targets and progression. The AR caller is
/// responsible for safety, placement, line of sight and verified geometry.
public struct MatchRules: Sendable {
    public let configuration: MatchConfiguration
    public private(set) var stats = MatchStatistics()
    public private(set) var playerHealth: Float = 100
    public private(set) var playerShield: Float = 0
    public private(set) var weaponEnergy: Float = 100
    public private(set) var heat: Float = 0
    public private(set) var charge: Float = 0
    public private(set) var isCharging = false
    public private(set) var isOverheated = false
    public private(set) var wave = 1
    public private(set) var drones: [MatchDrone] = []
    public private(set) var reloadRemaining: Float = 0
    public private(set) var cooldownRemaining: Float = 0
    public private(set) var activeBonuses: [BonusKind: Float] = [:]
    public private(set) var endReason: MatchEndReason?
    private var nextID = 0
    private var spawnedInWave = 0
    private var pendingReplacements: [MatchDrone] = []
    private var earnedBonuses: [BonusKind] = []
    private let tuning: GameplayTuning?
    private var shotPending = false

    public init(configuration: MatchConfiguration = MatchConfiguration(), tuning: GameplayTuning? = nil) {
        self.tuning = tuning
        var normalized = configuration
        if ![60, 120, 180].contains(normalized.timeLimit) { normalized.timeLimit = 60 }
        self.configuration = normalized
    }

    public var isFinished: Bool { endReason != nil }
    public var result: MatchResult {
        MatchResult(configuration: configuration, stats: stats, reason: endReason ?? .stopped, wave: wave)
    }

    public var remainingTime: Float? {
        guard configuration.mode == .timeAttack ||
                (configuration.mode == .training && !configuration.unlimitedTraining) else { return nil }
        return max(0, Float(configuration.timeLimit) - stats.elapsed)
    }

    public var maxActiveDrones: Int {
        switch configuration.mode {
        case .training: 1
        case .timeAttack: configuration.difficulty == .easy ? 1 : 2
        case .survival: min(tuning?.maxActiveDrones ?? 4, waveDroneCount, 1 + wave)
        }
    }

    public var availableBonus: BonusKind? { earnedBonuses.first }
    public var attacksDisabled: Bool {
        configuration.mode == .training || activeBonuses[.disable] != nil
    }

    public var speedMultiplier: Float {
        if activeBonuses[.disable] != nil ||
            (configuration.mode == .training && configuration.trainingTarget == .staticTarget) { return 0 }
        return activeBonuses[.slow] == nil ? 1 : 0.5
    }

    public var canBeginCharge: Bool { weaponReady && configuration.weapon == .nova && !isCharging }
    /// Energy left over after the last whole shot cannot fire another round.
    public var ammoRemaining: Int { tuning == nil ? Int(weaponEnergy / configuration.weapon.configuration.energyCost) : Int(weaponEnergy * Float(magazineCapacity) / 100 + 0.0001) }
    public var magazineCapacity: Int { tuning?.weapon(configuration.weapon).magazineCapacity ?? Int(100 / configuration.weapon.configuration.energyCost) }
    public var needsReload: Bool { ammoRemaining == 0 }
    public var reloadProgress: Float {
        guard reloadRemaining > 0 else { return 1 }
        return max(0, 1 - reloadRemaining / configuration.weapon.configuration.reloadDuration)
    }

    public var canFire: Bool {
        weaponReady && (configuration.weapon != .nova || charge >= 100)
    }

    private var weaponReady: Bool {
        !isFinished && !shotPending && cooldownRemaining == 0 && reloadRemaining == 0 && !isOverheated &&
            !needsReload
    }

    private var waveDroneCount: Int { min(24, wave + 2) }

    public var nextDroneKind: DroneKind? {
        guard !isFinished, drones.count < maxActiveDrones else { return nil }
        if let replacement = pendingReplacements.first { return replacement.kind }
        if configuration.mode != .survival { return DroneKind.allCases[nextID % DroneKind.allCases.count] }
        guard spawnedInWave < waveDroneCount else { return nil }
        if wave.isMultiple(of: 5) && spawnedInWave == waveDroneCount - 1 { return .titan }
        let kinds = DroneKind.allCases
        let unlockedKinds = min(kinds.count, wave)
        return kinds[spawnedInWave % unlockedKinds]
    }

    /// Call only after placement has been verified for `nextDroneKind`.
    @discardableResult
    public mutating func spawnDrone() -> MatchDrone? {
        guard let kind = nextDroneKind else { return nil }
        let drone: MatchDrone
        if !pendingReplacements.isEmpty {
            drone = pendingReplacements.removeFirst()
        } else {
            let boss = configuration.mode == .survival && wave.isMultiple(of: 5) && spawnedInWave == waveDroneCount - 1
            drone = MatchDrone(id: nextID, kind: kind, isBoss: boss, difficulty: configuration.difficulty, wave: wave)
            nextID += 1
            spawnedInWave += 1
        }
        drones.append(drone)
        return drone
    }

    public func drone(id: Int) -> MatchDrone? { drones.first { $0.id == id } }

    /// The physical location became invalid. Preserve health and wave quota so
    /// the drone can be installed again at a verified location.
    public mutating func discardDrone(id: Int) {
        guard let index = drones.firstIndex(where: { $0.id == id }) else { return }
        pendingReplacements.append(drones.remove(at: index))
        pendingReplacements.sort { $0.id < $1.id }
    }

    /// A cosmetic camouflage phase. Hit validity still depends on the physics query.
    public func isCamouflaged(id: Int) -> Bool {
        guard drone(id: id)?.kind == .phantom else { return false }
        let phase = (stats.elapsed + Float(id % 5)).truncatingRemainder(dividingBy: 8)
        return phase >= 6.5
    }

    public mutating func update(deltaTime: Float, active: Bool = true) {
        guard active, !isFinished, deltaTime.isFinite, deltaTime > 0 else { return }
        let delta = min(deltaTime, remainingTime ?? deltaTime)
        stats.elapsed += delta
        cooldownRemaining = max(0, cooldownRemaining - delta)
        let weapon = configuration.weapon.configuration
        heat = max(0, heat - weapon.heatRecoveryPerSecond * delta)
        if heat <= 35 { isOverheated = false }
        if reloadRemaining > 0 {
            reloadRemaining = max(0, reloadRemaining - delta)
            if reloadRemaining == 0 { weaponEnergy = 100 }
        }
        if isCharging {
            charge = min(100, charge + (delta / weapon.chargeDuration) * 100)
        }
        for (bonus, remaining) in activeBonuses {
            if remaining <= delta {
                activeBonuses.removeValue(forKey: bonus)
                if bonus == .shield { playerShield = 0 }
            } else {
                activeBonuses[bonus] = remaining - delta
            }
        }
        if remainingTime == 0 { finish(reason: .timeExpired) }
    }

    public mutating func beginCharge() {
        guard canBeginCharge else { return }
        isCharging = true
        charge = 0
    }

    public mutating func cancelCharge() {
        isCharging = false
        charge = 0
    }

    @discardableResult
    public mutating func fire() -> Bool {
        guard canFire else { return false }
        let weapon = configuration.weapon.configuration
        shotPending = true
        stats.shots += 1
        if let tuning {
            weaponEnergy = max(0, weaponEnergy - 100 / Float(magazineCapacity))
            cooldownRemaining = 1 / tuning.weapon(configuration.weapon).shotsPerSecond
        } else {
            weaponEnergy -= weapon.energyCost
            cooldownRemaining = 1 / weapon.shotsPerSecond
        }
        heat = min(100, heat + weapon.heatPerShot)
        if heat >= 100 { isOverheated = true }
        cancelCharge()
        if needsReload { reloadRemaining = weapon.reloadDuration }
        return true
    }

    public mutating func cancelShot() {
        guard shotPending else { return }
        shotPending = false
        stats.shots -= 1
    }

    @discardableResult
    public mutating func resolveShot(_ result: ShotResult, targetID: Int? = nil, distance: Float? = nil) -> ShotResolution? {
        guard shotPending, !isFinished else { return nil }
        shotPending = false
        guard result == .hit else {
            stats.combo = 0
            return result == .blocked ? .blocked : .miss
        }
        let weapon = configuration.weapon.configuration
        guard let targetID, let index = drones.firstIndex(where: { $0.id == targetID }),
              let distance, distance.isFinite, distance >= 0, distance <= weapon.range else {
            stats.combo = 0
            return .miss
        }
        stats.hits += 1
        stats.combo += 1
        stats.bestStreak = max(stats.bestStreak, stats.combo)
        let comboBonus = configuration.mode == .timeAttack ? min(10, stats.combo - 1) * 5 : 0
        let multiplier = activeBonuses[.scoreMultiplier] == nil ? 1 : 2
        stats.score += (10 + comboBonus) * multiplier

        let damage = tuning?.weapon(configuration.weapon).damage ?? weapon.damage
        let absorbed = min(drones[index].shield, damage)
        drones[index].shield -= absorbed
        drones[index].health = max(0, drones[index].health - (damage - absorbed))
        if drones[index].health > 0 { return .hit }

        let killed = drones.remove(at: index)
        stats.kills += 1
        stats.score += killed.score * multiplier
        if stats.kills.isMultiple(of: 3) {
            let bonuses = BonusKind.allCases
            earnedBonuses.append(bonuses[(stats.kills / 3 - 1) % bonuses.count])
        }
        if configuration.mode == .survival && spawnedInWave == waveDroneCount &&
            drones.isEmpty && pendingReplacements.isEmpty {
            wave += 1
            spawnedInWave = 0
        }
        return .destroyed
    }

    public mutating func reload() {
        guard !isFinished, reloadRemaining == 0, weaponEnergy < 100 else { return }
        cancelCharge()
        reloadRemaining = configuration.weapon.configuration.reloadDuration
    }

    @discardableResult
    public mutating func receiveAttack(from id: Int) -> Bool {
        guard !isFinished, !attacksDisabled, let drone = drone(id: id) else { return false }
        return applyProjectileDamage(drone.attackDamage)
    }

    /// The caller checks attacksDisabled at launch. A confirmed impact uses
    /// launch damage even if the source was disabled or destroyed in flight.
    @discardableResult
    public mutating func applyProjectileDamage(_ damage: Float) -> Bool {
        guard !isFinished, configuration.mode != .training, damage.isFinite, damage > 0 else { return false }
        let absorbed = min(playerShield, damage)
        playerShield -= absorbed
        playerHealth = max(0, playerHealth - (damage - absorbed))
        if playerHealth == 0 { finish(reason: .defeated) }
        return true
    }

    @discardableResult
    public mutating func activateBonus() -> Bool {
        guard !isFinished, let bonus = availableBonus else { return false }
        earnedBonuses.removeFirst()
        applyBonus(bonus)
        return true
    }

    public mutating func applyBonus(_ bonus: BonusKind) {
        guard !isFinished else { return }
        switch bonus {
        case .shield:
            playerShield = 100
        case .energyRecharge:
            weaponEnergy = 100
            reloadRemaining = 0
            heat = 0
            isOverheated = false
        case .slow, .disable, .scoreMultiplier: break
        }
        if bonus.duration > 0 { activeBonuses[bonus] = bonus.duration }
    }

    public mutating func finish(reason: MatchEndReason = .stopped) {
        guard !isFinished else { return }
        cancelCharge()
        cancelShot()
        endReason = reason
    }
}
