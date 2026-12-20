import CoreHaptics
import UIKit
import VectorARCore

@MainActor
final class GameHaptics {
    private var engine: CHHapticEngine?
    private var patterns: [SoundCue: CHHapticPattern] = [:]
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let heavy = UIImpactFeedbackGenerator(style: .heavy)

    func play(_ cue: SoundCue) {
        guard GamePreferences.shared.hapticsEnabled else { return }
        guard !cue.isLoop, ![.charging, .whistle, .shield, .heartbeat].contains(cue) else { return }
        do {
            guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
                fallback(cue)
                return
            }
            if engine == nil {
                let newEngine = try CHHapticEngine()
                newEngine.playsHapticsOnly = true
                try newEngine.start()
                engine = newEngine
            }
            guard let engine else { return }
            let pattern: CHHapticPattern
            if let cached = patterns[cue] {
                pattern = cached
            } else {
                pattern = try CHHapticPattern(events: events(for: cue), parameters: [])
                patterns[cue] = pattern
            }
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            // An interruption may have stopped the engine. Recreate it on the next cue.
            engine = nil
            fallback(cue)
        }
    }

    func stop() {
        engine?.stop(completionHandler: nil)
        engine = nil
    }

    private func events(for cue: SoundCue) -> [CHHapticEvent] {
        switch cue {
        case .pulse:
            [transient(0.72, 0.92, at: 0)]
        case .flux:
            [transient(0.44, 1, at: 0)]
        case .nova:
            [transient(0.95, 0.45, at: 0), continuous(0.72, 0.16, at: 0.012, duration: 0.12)]
        case .arc:
            [transient(0.78, 0.85, at: 0), transient(0.52, 0.75, at: 0.025), transient(0.35, 0.5, at: 0.05)]
        case .hit:
            [transient(0.68, 0.74, at: 0), transient(0.24, 0.9, at: 0.032)]
        case .destroyed:
            [transient(0.95, 0.45, at: 0), continuous(0.6, 0.16, at: 0.025, duration: 0.16),
             transient(0.7, 0.38, at: 0.14)]
        case .enemy:
            [transient(1, 0.14, at: 0), transient(0.9, 0.23, at: 0.085)]
        case .blocked:
            [transient(0.30, 0.36, at: 0)]
        case .bonus:
            [transient(0.38, 0.6, at: 0), transient(0.53, 0.84, at: 0.08)]
        case .reload:
            [transient(0.34, 0.72, at: 0), transient(0.56, 0.4, at: 0.16)]
        default:
            []
        }
    }

    private func transient(_ intensity: Float, _ sharpness: Float, at time: TimeInterval) -> CHHapticEvent {
        CHHapticEvent(eventType: .hapticTransient, parameters: parameters(intensity, sharpness), relativeTime: time)
    }

    private func continuous(_ intensity: Float, _ sharpness: Float, at time: TimeInterval,
                            duration: TimeInterval) -> CHHapticEvent {
        CHHapticEvent(eventType: .hapticContinuous, parameters: parameters(intensity, sharpness),
                      relativeTime: time, duration: duration)
    }

    private func parameters(_ intensity: Float, _ sharpness: Float) -> [CHHapticEventParameter] {
        [CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
         CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)]
    }

    private func fallback(_ cue: SoundCue) {
        switch cue {
        case .enemy, .destroyed, .nova: heavy.impactOccurred()
        case .arc, .pulse, .hit: medium.impactOccurred()
        default: light.impactOccurred()
        }
    }
}
