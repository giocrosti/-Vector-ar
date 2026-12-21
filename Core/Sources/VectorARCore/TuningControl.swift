public enum TuningControl: String, Sendable, CaseIterable {
    case hitboxScale
    case meshTolerance
    case bulletRadius
    case assistRange
    case adsAssistMultiplier
    case autoAssistMultiplier
    case phantomOpacity
    public var spec: (group: String, title: String, initial: Float, range: ClosedRange<Float>, step: Float) {
        switch self {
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
