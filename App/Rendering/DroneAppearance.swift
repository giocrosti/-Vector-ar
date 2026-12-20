import RealityKit
import simd

/// Keeps references into a single drone model so frame updates never search its hierarchy.
@MainActor
final class DroneAppearance {
    private weak var model: Entity?
    private let rotors: [Entity]
    private let details: [Entity]
    private let trails: [Entity]
    private let smoke: Entity?
    private let shield: Entity?
    private let ripple: Entity?
    private var showingDetails = true
    private var emittingTrails = false
    private var emittingSmoke = false
    private var rippleRemaining: Float = 0
    private let rippleDuration: Float = 0.32

    init(model: Entity) {
        self.model = model
        rotors = model.children.filter { $0.name.hasPrefix("rotor") }
        details = model.children.filter { $0.name == "detail" }
        trails = model.children.filter { $0.name.hasPrefix("motorTrail") }
        smoke = model.findEntity(named: "damageSmoke")
        shield = model.findEntity(named: "shield")
        ripple = model.findEntity(named: "shieldRipple")
    }

    func update(elapsed: Float, deltaTime: Float, distance: Float, health: Float, detailed: Bool, reduced: Bool) {
        let close = distance < 5.5
        let fullDetail = detailed && close && !reduced
        if fullDetail != showingDetails {
            showingDetails = fullDetail
            for detail in details { detail.isEnabled = fullDetail }
        }
        animateRotors(elapsed: elapsed, active: !reduced && distance < 7)

        let trailEnabled = fullDetail
        if trailEnabled != emittingTrails {
            emittingTrails = trailEnabled
            for trail in trails { setEmitter(trail, enabled: trailEnabled) }
        }
        let smokeEnabled = health.isFinite && health < 0.30 && health > 0 && distance < 7 && !reduced
        if smokeEnabled != emittingSmoke {
            emittingSmoke = smokeEnabled
            if let smoke { setEmitter(smoke, enabled: smokeEnabled) }
        }

        if rippleRemaining > 0, let ripple {
            rippleRemaining = max(0, rippleRemaining - max(0, deltaTime))
            let progress = 1 - rippleRemaining / rippleDuration
            ripple.scale = SIMD3(repeating: reduced ? 1 : 0.38 + progress * 1.85)
            ripple.components.set(OpacityComponent(opacity: 1 - progress))
            ripple.isEnabled = rippleRemaining > 0
        }
    }

    func animateRotors(elapsed: Float, active: Bool) {
        guard active else { return }
        for (index, rotor) in rotors.enumerated() {
            rotor.orientation = simd_quatf(angle: elapsed * (index.isMultiple(of: 2) ? 52 : -52), axis: [0, 1, 0])
        }
    }

    func setShield(active: Bool) {
        if shield?.isEnabled != active { shield?.isEnabled = active }
    }

    func shieldHit(at worldPoint: SIMD3<Float>) {
        guard let model, let ripple else { return }
        let point = model.convert(position: worldPoint, from: nil)
        let lengthSquared = simd_length_squared(point)
        guard lengthSquared.isFinite, lengthSquared > 0.000001 else { return }
        let outward = simd_normalize(point)
        ripple.position = outward * 0.345
        ripple.orientation = simd_quatf(from: SIMD3<Float>(0, 0, 1), to: outward)
        ripple.scale = SIMD3(repeating: 0.38)
        ripple.components.set(OpacityComponent(opacity: 1))
        ripple.isEnabled = true
        rippleRemaining = rippleDuration
    }

    private func setEmitter(_ entity: Entity, enabled: Bool) {
        guard var emitter = entity.components[ParticleEmitterComponent.self], emitter.isEmitting != enabled else { return }
        emitter.isEmitting = enabled
        entity.components.set(emitter)
    }
}
