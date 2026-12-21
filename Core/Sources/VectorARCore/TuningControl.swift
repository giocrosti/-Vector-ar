public enum TuningControl: String, Sendable, CaseIterable {
    case hitboxScale
    case meshTolerance
    case bulletRadius
    case assistRange
    case adsAssistMultiplier
    case autoAssistMultiplier
    case phantomOpacity
    case scoutSpeed
    case scoutAcceleration
    case scoutDodge
    case scoutOrbit
    case sentinelSpeed
    case sentinelAcceleration
    case sentinelDodge
    case sentinelOrbit
    case titanSpeed
    case titanAcceleration
    case titanDodge
    case titanOrbit
    case phantomSpeed
    case phantomAcceleration
    case phantomDodge
    case phantomOrbit
    case doubleHitWindow
    case dodgeDelay
    case dodgeCooldown
    case dodgeMinimum
    case dodgeMaximum
    case attackRest
    case slotMinimum
    case slotMaximum
    case hoverMinimum
    case hoverMaximum
    case blinkMinimum
    case blinkMaximum
    case spawnMinimum
    case spawnMaximum
    case waveSpeedGain
    case waveSpeedCap
    case easySpeed
    case normalSpeed
    case hardSpeed
    case expertSpeed
    public var spec: (group: String, title: String, initial: Float, range: ClosedRange<Float>, step: Float) {
        switch self {
        case .scoutSpeed: ("Scout", "Velocità (m/s)", 1.2, 0.2...3, 0.05)
        case .scoutAcceleration: ("Scout", "Accelerazione (m/s²)", 3, 0.5...8, 0.05)
        case .scoutDodge: ("Scout", "Probabilità di schivata", 0.35, 0...1, 0.05)
        case .scoutOrbit: ("Scout", "Orbita (m)", 3, 1.5...6, 0.05)
        case .sentinelSpeed: ("Sentinel", "Velocità (m/s)", 0.8, 0.2...3, 0.05)
        case .sentinelAcceleration: ("Sentinel", "Accelerazione (m/s²)", 2, 0.5...8, 0.05)
        case .sentinelDodge: ("Sentinel", "Probabilità di schivata", 0.15, 0...1, 0.05)
        case .sentinelOrbit: ("Sentinel", "Orbita (m)", 3.8, 1.5...6, 0.05)
        case .titanSpeed: ("Titan", "Velocità (m/s)", 0.5, 0.2...3, 0.05)
        case .titanAcceleration: ("Titan", "Accelerazione (m/s²)", 1.2, 0.5...8, 0.05)
        case .titanDodge: ("Titan", "Probabilità di schivata", 0, 0...1, 0.05)
        case .titanOrbit: ("Titan", "Orbita (m)", 2.6, 1.5...6, 0.05)
        case .phantomSpeed: ("Phantom", "Velocità (m/s)", 1, 0.2...3, 0.05)
        case .phantomAcceleration: ("Phantom", "Accelerazione (m/s²)", 2.5, 0.5...8, 0.05)
        case .phantomDodge: ("Phantom", "Probabilità di schivata", 0.45, 0...1, 0.05)
        case .phantomOrbit: ("Phantom", "Orbita (m)", 4.2, 1.5...6, 0.05)
        case .doubleHitWindow: ("Manovre", "Due colpi entro (s)", 1.5, 0.5...3, 0.05)
        case .dodgeDelay: ("Manovre", "Stordimento (s)", 0.2, 0.1...0.5, 0.05)
        case .dodgeCooldown: ("Manovre", "Recupero schivata (s)", 4, 1...8, 0.05)
        case .dodgeMinimum: ("Manovre", "Schivata minima (m)", 0.4, 0.1...0.4, 0.05)
        case .dodgeMaximum: ("Manovre", "Schivata massima (m)", 0.7, 0.4...1, 0.05)
        case .attackRest: ("Manovre", "Sosta dopo attacco (s)", 0.4, 0.1...1, 0.05)
        case .slotMinimum: ("Manovre", "Permanenza minima (s)", 4, 2...5, 0.05)
        case .slotMaximum: ("Manovre", "Permanenza massima (s)", 7, 5...10, 0.05)
        case .hoverMinimum: ("Manovre", "Sosta minima (s)", 1, 0.2...1.5, 0.05)
        case .hoverMaximum: ("Manovre", "Sosta massima (s)", 2, 1.5...4, 0.05)
        case .blinkMinimum: ("Manovre", "Salto minimo (s)", 10, 5...12, 0.05)
        case .blinkMaximum: ("Manovre", "Salto massimo (s)", 14, 12...22, 0.05)
        case .spawnMinimum: ("Manovre", "Ingresso minimo (m)", 3, 2...4, 0.05)
        case .spawnMaximum: ("Manovre", "Ingresso massimo (m)", 5, 4...7, 0.05)
        case .waveSpeedGain: ("Manovre", "Velocità per ondata", 0.03, 0...0.1, 0.01)
        case .waveSpeedCap: ("Manovre", "Incremento massimo", 0.45, 0...1, 0.05)
        case .easySpeed: ("Manovre", "Facile ×", 0.8, 0.4...1, 0.05)
        case .normalSpeed: ("Manovre", "Normale ×", 1, 0.7...1.3, 0.05)
        case .hardSpeed: ("Manovre", "Difficile ×", 1.1, 0.8...1.5, 0.05)
        case .expertSpeed: ("Manovre", "Estrema ×", 1.2, 1...2, 0.05)
        case .hitboxScale: ("Bersagli", "Dimensione bersaglio ×", 1.35, 1...1.8, 0.05)
        case .meshTolerance: ("Bersagli", "Tolleranza mesh (m)", 0.2, 0...0.4, 0.01)
        case .bulletRadius: ("Bersagli", "Raggio del tiro (m)", 0.025, 0.02...0.03, 0.001)
        case .assistRange: ("Bersagli", "Assistenza piena (m)", 8, 2...15, 0.5)
        case .adsAssistMultiplier: ("Bersagli", "Assistenza in mira ×", 1.25, 1...2, 0.05)
        case .autoAssistMultiplier: ("Bersagli", "Assistenza automatiche ×", 0.8, 0.5...1, 0.05)
        case .phantomOpacity: ("Bersagli", "Visibilità Phantom", 0.2, 0.15...0.25, 0.01)
        }
    }
}
