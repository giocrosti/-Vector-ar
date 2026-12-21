import Foundation

public enum SoundCue: String, CaseIterable, Sendable {
    case pulse, flux, nova, arc, hit, blocked, destroyed, enemy, bonus, reload, ambient, charging, whistle, shield, heartbeat
    case confirmed, shieldImpact, shieldBreak
    case droneScout, droneSentinel, droneTitan, dronePhantom, musicTension

    public static func weapon(_ kind: WeaponKind) -> SoundCue {
        switch kind {
        case .pulse: .pulse
        case .flux: .flux
        case .nova: .nova
        case .arc: .arc
        }
    }

    public static func drone(_ kind: DroneKind) -> SoundCue {
        switch kind {
        case .scout: .droneScout
        case .sentinel: .droneSentinel
        case .titan: .droneTitan
        case .phantom: .dronePhantom
        }
    }

    public var isLoop: Bool {
        switch self {
        case .ambient, .musicTension, .droneScout, .droneSentinel, .droneTitan, .dronePhantom: true
        default: false
        }
    }
}

/// Deterministic, original mono waveforms. The app builds AVAudio buffers from them.
public enum SoundDesign {
    public static func samples(for cue: SoundCue, sampleRate: Int = 44_100) -> [Float] {
        guard (8_000...96_000).contains(sampleRate) else { return [] }
        if cue.isLoop { return loop(for: cue, sampleRate: sampleRate) }

        let profile: (duration: Double, start: Double, end: Double, noise: Double, decay: Double, level: Double)
        switch cue {
        case .pulse: profile = (0.19, 920, 180, 0.10, 4, 0.60)
        case .flux: profile = (0.095, 740, 330, 0.22, 4.5, 0.48)
        case .nova: profile = (0.42, 350, 65, 0.28, 4, 0.72)
        case .arc: profile = (0.24, 380, 110, 0.52, 4, 0.52)
        case .confirmed: profile = (0.064, 2200, 1550, 0.06, 3, 0.46)
        case .shieldImpact: profile = (0.22, 620, 1220, 0.12, 3, 0.69)
        case .shieldBreak: profile = (0.34, 1780, 110, 0.56, 3, 0.85)
        case .hit: profile = (0.13, 1350, 850, 0.09, 3.5, 0.52)
        case .blocked: profile = (0.12, 340, 90, 0.42, 4, 0.45)
        case .destroyed: profile = (0.48, 180, 42, 0.66, 4, 0.68)
        case .enemy: profile = (0.28, 500, 140, 0.22, 3, 0.55)
        case .bonus: profile = (0.35, 430, 1050, 0.02, 2, 0.40)
        case .reload: profile = (0.30, 190, 480, 0.12, 2.5, 0.36)
        case .charging: profile = (0.60, 220, 1300, 0.03, -0.75, 0.21)
        case .whistle: profile = (0.25, 2100, 370, 0.38, 2, 0.46)
        case .shield: profile = (0.37, 245, 42, 0.46, 3.2, 0.86)
        case .heartbeat: profile = (0.21, 94, 41, 0.03, 5, 0.65)
        case .ambient, .musicTension, .droneScout, .droneSentinel, .droneTitan, .dronePhantom: return []
        }
        let count = max(2, Int(profile.duration * Double(sampleRate)))
        var noiseSeed: UInt64 = 0x9E3779B97F4A7C15
        var output: [Float] = []
        output.reserveCapacity(count)
        for index in 0..<count {
            let t = Double(index) / Double(sampleRate)
            let progress = Double(index) / Double(count - 1)
            let phase = 2 * Double.pi * (profile.start * t + 0.5 * (profile.end - profile.start) * t * t / profile.duration)
            noiseSeed = noiseSeed &* 6_364_136_223_846_793_005 &+ 1
            let noise = Double((noiseSeed >> 40) & 0xFFFFFF) / Double(0xFFFFFF) * 2 - 1
            let tone = 0.75 * sin(phase) + 0.25 * sin(phase * 1.5)
            let envelope = min(1, t / 0.006) * exp(-profile.decay * progress) * min(1, (1 - progress) * 16)
            let value = profile.level * envelope * ((1 - profile.noise) * tone + profile.noise * noise)
            output.append(Float(min(1, max(-1, value))))
        }
        return output
    }

    private static func loop(for cue: SoundCue, sampleRate: Int) -> [Float] {
        if cue == .ambient || cue == .musicTension {
            let notes: [Double] = [55, 65.5, 49, 73.5]
            return (0..<(sampleRate * 8)).map { index in
                let t = Double(index) / Double(sampleRate)
                // Both stems share an eight-second, 120 BPM transport.
                let step = (t * 2).truncatingRemainder(dividingBy: 1)
                let articulation = min(1, step * 23) * exp(-4 * step)
                let bass = notes[Int(t / 2) % notes.count]
                let tone = cue == .ambient
                    ? sin(2 * .pi * bass * t) + 0.35 * sin(4 * .pi * bass * t)
                    : sin(2 * .pi * bass * 4 * t) + 0.25 * sin(2 * .pi * bass * 6 * t)
                return Float(0.19 * articulation * tone)
            }
        }
        let carrier: Double
        switch cue {
        case .droneScout: carrier = 112
        case .droneSentinel: carrier = 84
        case .droneTitan: carrier = 48
        case .dronePhantom: carrier = 146
        default: return []
        }
        return (0..<(sampleRate * 2)).map { index in
            let t = Double(index) / Double(sampleRate)
            let modulation = 0.75 + 0.25 * sin(2 * .pi * 8 * t)
            let motor = sin(2 * .pi * carrier * t) + 0.30 * sin(4 * .pi * carrier * t)
            return Float(0.21 * modulation * motor)
        }
    }
}
