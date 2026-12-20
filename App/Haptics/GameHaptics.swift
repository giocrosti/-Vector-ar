import CoreHaptics
import UIKit
import VectorARCore

@MainActor
final class GameHaptics {
    private var engine: CHHapticEngine?

    func play(_ cue: SoundCue) {
        guard GamePreferences.shared.hapticsEnabled else { return }
        let profile: (Float, Float, Bool)
        switch cue {
        case .pulse, .flux: profile = (0.68, 0.92, false)
        case .nova, .arc: profile = (0.8, 0.45, false)
        case .hit: profile = (0.65, 0.85, false)
        case .destroyed: profile = (0.9, 0.4, true)
        case .enemy: profile = (1, 0.18, true)
        case .blocked: profile = (0.35, 0.3, false)
        case .bonus, .reload: profile = (0.4, 0.65, true)
        case .charging, .whistle, .shield, .heartbeat, .ambient: return
        }
        do {
            guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else {
                UIImpactFeedbackGenerator(style: .light).impactOccurred()
                return
            }
            if engine == nil {
                let newEngine = try CHHapticEngine()
                newEngine.playsHapticsOnly = true
                try newEngine.start()
                engine = newEngine
            }
            guard let engine else { return }
            let parameters = [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: profile.0),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: profile.1)
            ]
            var events = [CHHapticEvent(eventType: .hapticTransient, parameters: parameters, relativeTime: 0)]
            if profile.2 { events.append(CHHapticEvent(eventType: .hapticTransient, parameters: parameters, relativeTime: 0.065)) }
            let pattern = try CHHapticPattern(events: events, parameters: [])
            let player = try engine.makePlayer(with: pattern)
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            // An interruption may have stopped the engine. Recreate it on the next cue.
            engine = nil
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    func stop() {
        engine?.stop(completionHandler: nil)
        engine = nil
    }
}
