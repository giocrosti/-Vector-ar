import RealityKit
import UIKit
import VectorARCore
import simd

/// Camera-relative weapon, muzzle and moving magazine. Model resources are
/// allocated when the selected weapon changes; frame updates only move entities.
@MainActor
final class WeaponRig {
    private weak var view: ARView?
    private weak var room: VirtualRoom?
    private var anchor: AnchorEntity?
    private var model: WeaponModel?
    private var previousCamera: Transform?
    private var aimingAmount: Float = 0
    private var recoil: Float = 0
    private var flashRemaining: Float = 0
    private var sway = SIMD3<Float>.zero
    private var swayRotation = SIMD3<Float>.zero
    private var reloadAmount: Float = 0
    private var magazineAmount: Float = 0
    private var elapsed: Float = 0
    private var visible = true

    func connect(_ view: ARView, weapon: WeaponKind, room: VirtualRoom? = nil) {
        guard self.view !== view || model?.kind != weapon else { return }
        disconnect()
        self.view = view
        self.room = room
        let cameraAnchor = room == nil ? AnchorEntity(.camera) : AnchorEntity(world: SIMD3<Float>.zero)
        if let room { cameraAnchor.transform = Transform(matrix: room.cameraMatrix) }
        let weaponModel = WeaponModel(kind: weapon)
        cameraAnchor.name = "playerWeapon"
        cameraAnchor.addChild(weaponModel.root)
        view.scene.addAnchor(cameraAnchor)
        anchor = cameraAnchor
        model = weaponModel
        previousCamera = cameraAnchor.transform
        if room == nil { previousCamera = view.cameraTransform }
        cameraAnchor.isEnabled = visible
        applyPose()
    }

    func setVisible(_ visible: Bool) {
        self.visible = visible
        anchor?.isEnabled = visible
        if !visible {
            previousCamera = nil
            recoil = 0
            flashRemaining = 0
            model?.flash.isEnabled = false
            model?.clearMuzzleParticles()
        }
    }

    /// Camera tracking and the rig pose are sampled together, so a tracer can
    /// begin at the moving muzzle within the same frame as the trigger event.
    var muzzlePosition: SIMD3<Float>? {
        guard visible, let view, let model else { return nil }
        let local = model.root.position + model.root.orientation.act(model.muzzleOffset)
        let world = (room?.cameraMatrix ?? view.cameraTransform.matrix) * SIMD4<Float>(local.x, local.y, local.z, 1)
        return SIMD3(world.x, world.y, world.z)
    }

    func fire() {
        guard let model, visible else { return }
        let strength: Float = switch model.kind {
        case .pulse: 0.72
        case .flux: 0.42
        case .nova: 1.0
        case .arc: 0.88
        }
        recoil = min(1.35, recoil + strength)
        flashRemaining = 0.075
        applyPose()
        if !GamePreferences.shared.reduceEffects && !UIAccessibility.isReduceMotionEnabled {
            let budget = DevicePerformance.tuning(for: GamePreferences.shared.graphicsProfile).particleLimit
            model.emitMuzzleParticles(count: min(budget, model.kind == .nova ? 10 : 6))
        }
    }

    func update(deltaTime: Float, aiming: Bool, reloadProgress: Float, reloading: Bool) {
        guard let view, model != nil, visible, deltaTime.isFinite, deltaTime > 0 else { return }
        let dt = min(deltaTime, 0.05)
        elapsed += dt
        let reducedMotion = UIAccessibility.isReduceMotionEnabled
        let camera = room.map { Transform(matrix: $0.cameraMatrix) } ?? view.cameraTransform
        if room != nil { anchor?.transform = camera }

        var targetSway = SIMD3<Float>.zero
        var targetRotation = SIMD3<Float>.zero
        if let previous = previousCamera, !reducedMotion {
            let turn = previous.rotation.inverse * camera.rotation
            let direction: Float = turn.real < 0 ? -1 : 1
            let angular = turn.imag * (direction * (1 / max(dt, 1 / 120)) * 0.018)
            let movement = camera.rotation.inverse.act(camera.translation - previous.translation)
            let linear = movement / max(dt, 1 / 120)
            targetSway = bounded(SIMD3(-angular.y - linear.x * 0.009,
                                       angular.x - linear.y * 0.009,
                                       -linear.z * 0.009), limit: 0.018)
            targetRotation = bounded(SIMD3(-angular.x * 5, -angular.y * 5, angular.y * 4),
                                     limit: 0.115)
        }
        previousCamera = camera
        sway += (targetSway - sway) * (1 - exp(-10 * dt))
        swayRotation += (targetRotation - swayRotation) * (1 - exp(-12 * dt))
        aimingAmount += ((aiming ? 1 : 0) - aimingAmount) * (1 - exp(-18 * dt))
        recoil *= exp(-21 * dt)
        flashRemaining = max(0, flashRemaining - dt)

        let progress = reloading ? min(1, max(0, reloadProgress)) : 0
        reloadAmount = reloading && !reducedMotion ? sin(progress * .pi) : 0
        // The power magazine lowers, clears the housing and seats again.
        let extraction = min(1, max(0, (progress - 0.12) / 0.20))
        let insertion = min(1, max(0, (0.90 - progress) / 0.30))
        magazineAmount = reloading && !reducedMotion ? min(extraction, insertion) : 0
        applyPose()
    }

    func disconnect() {
        anchor?.removeFromParent()
        anchor = nil
        room = nil
        model = nil
        view = nil
        previousCamera = nil
        aimingAmount = 0
        recoil = 0
        flashRemaining = 0
        sway = .zero
        swayRotation = .zero
        reloadAmount = 0
        magazineAmount = 0
        elapsed = 0
    }

    private func bounded(_ value: SIMD3<Float>, limit: Float) -> SIMD3<Float> {
        SIMD3(min(limit, max(-limit, value.x)),
              min(limit, max(-limit, value.y)),
              min(limit, max(-limit, value.z)))
    }

    private func applyPose() {
        guard let model else { return }
        let reducedMotion = UIAccessibility.isReduceMotionEnabled
        let hip = SIMD3<Float>(0.118, -0.128, -0.32)
        let ads = SIMD3<Float>(0, -0.064, -0.36)
        let aimStability = 1 - aimingAmount * 0.80
        let kick = reducedMotion ? recoil * 0.22 : recoil
        let idle = reducedMotion ? 0 : sin(elapsed * 2.4) * 0.0016 * aimStability
        model.root.position = hip + (ads - hip) * aimingAmount
            + sway * aimStability
            + SIMD3(0, idle - reloadAmount * 0.072, kick * 0.026 + reloadAmount * 0.025)
        let pitch = simd_quatf(angle: swayRotation.x * aimStability + kick * 0.10 - reloadAmount * 0.24,
                               axis: SIMD3(1, 0, 0))
        let yaw = simd_quatf(angle: swayRotation.y * aimStability + (1 - aimingAmount) * 0.045,
                             axis: SIMD3(0, 1, 0))
        let roll = simd_quatf(angle: swayRotation.z * aimStability - reloadAmount * 0.43,
                              axis: SIMD3(0, 0, 1))
        model.root.orientation = yaw * pitch * roll
        model.magazine.position = model.magazineRest + SIMD3(0.018 * magazineAmount, -0.064 * magazineAmount, 0)
        model.magazine.orientation = simd_quatf(angle: magazineAmount * 0.24, axis: SIMD3(0, 0, 1))
        model.flash.isEnabled = flashRemaining > 0
        if flashRemaining > 0 {
            let life = flashRemaining / 0.075
            model.flash.scale = SIMD3(repeating: 0.35 + life * 0.80)
            model.flash.orientation = simd_quatf(angle: (1 - life) * 0.65, axis: SIMD3(0, 0, 1))
        }
    }
}

@MainActor
private final class WeaponModel {
    let kind: WeaponKind
    let root = Entity()
    let magazine = Entity()
    let flash = Entity()
    private let muzzleEmitter = Entity()
    private let muzzleTemplate: ParticleEmitterComponent
    let magazineRest = SIMD3<Float>(0, -0.055, 0.015)
    let muzzleOffset: SIMD3<Float>

    init(kind: WeaponKind) {
        self.kind = kind
        let tint: UIColor
        let receiverColor: UIColor
        let width: Float
        let front: Float
        switch kind {
        case .pulse:
            tint = UIColor(red: 0.22, green: 0.94, blue: 1, alpha: 1)
            receiverColor = UIColor(red: 0.25, green: 0.34, blue: 0.38, alpha: 1)
            width = 0.062
            front = -0.153
        case .flux:
            tint = UIColor(red: 0.27, green: 0.59, blue: 1, alpha: 1)
            receiverColor = UIColor(red: 0.19, green: 0.27, blue: 0.38, alpha: 1)
            width = 0.058
            front = -0.178
        case .nova:
            tint = UIColor(red: 0.66, green: 0.98, blue: 0.79, alpha: 1)
            receiverColor = UIColor(red: 0.38, green: 0.43, blue: 0.32, alpha: 1)
            width = 0.086
            front = -0.172
        case .arc:
            tint = UIColor(red: 1, green: 0.55, blue: 0.19, alpha: 1)
            receiverColor = UIColor(red: 0.47, green: 0.26, blue: 0.17, alpha: 1)
            width = 0.079
            front = -0.145
        }
        muzzleOffset = SIMD3(0, 0.004, front - 0.011)
        muzzleTemplate = ParticleVisuals.sparks(color: tint, size: 0.009, speed: 0.95, lifetime: 0.13)
        root.name = kind.rawValue + "Weapon"
        let shell = SimpleMaterial(color: receiverColor, roughness: 0.30, isMetallic: true)
        let graphite = SimpleMaterial(color: UIColor(red: 0.045, green: 0.055, blue: 0.069, alpha: 1),
                                      roughness: 0.48, isMetallic: true)
        let alloy = SimpleMaterial(color: UIColor(white: 0.53, alpha: 1), roughness: 0.24, isMetallic: true)
        let rubber = SimpleMaterial(color: UIColor(white: 0.075, alpha: 1), roughness: 0.86, isMetallic: false)
        let glow = UnlitMaterial(color: tint)
        let white = UnlitMaterial(color: .white)

        func box(_ size: SIMD3<Float>, _ position: SIMD3<Float>, _ material: any Material,
                 corner: Float = 0.003, parent: Entity? = nil, roll: Float = 0) {
            let entity = ModelEntity(mesh: .generateBox(size: size, cornerRadius: corner), materials: [material])
            entity.position = position
            entity.orientation = simd_quatf(angle: roll, axis: SIMD3(0, 0, 1))
            (parent ?? root).addChild(entity)
        }

        func cylinder(_ radius: Float, _ length: Float, _ position: SIMD3<Float>,
                      _ material: any Material, axis: SIMD3<Float> = [0, 0, 1]) {
            let entity = ModelEntity(mesh: .generateCylinder(height: length, radius: radius), materials: [material])
            entity.position = position
            entity.orientation = simd_quatf(from: SIMD3(0, 1, 0), to: axis)
            root.addChild(entity)
        }

        // Receiver with contrasting raised panels, inset charge indicator, rails,
        // a textured grip and a replaceable power magazine.
        box([width, 0.055, 0.150], [0, 0, 0.005], graphite, corner: 0.009)
        box([width * 0.91, 0.016, 0.138], [0, 0.030, 0.008], shell, corner: 0.005)
        box([width * 0.74, 0.017, 0.131], [0, -0.027, 0.008], shell, corner: 0.004)
        box([width * 0.78, 0.042, 0.030], [0, -0.005, 0.088], shell, corner: 0.007)
        box([width * 0.62, 0.025, 0.016], [0, -0.005, 0.104], rubber, corner: 0.004)
        box([width * 0.50, 0.069, 0.040], [0, -0.054, 0.062], rubber, corner: 0.008)
        for index in 0..<4 {
            box([width * 0.53, 0.004, 0.037], [0, -0.041 - Float(index) * 0.011, 0.063],
                graphite, corner: 0.001)
        }
        root.addChild(magazine)
        magazine.position = magazineRest
        box([width * 0.61, 0.045, 0.059], .zero, shell, corner: 0.007, parent: magazine)
        box([width * 0.72, 0.012, 0.066], [0, -0.021, 0], graphite, corner: 0.003, parent: magazine)
        box([width * 0.22, 0.030, 0.006], [0, 0, 0.030], glow, corner: 0.002, parent: magazine)

        for side in [-1, 1] as [Float] {
            let x = width * side * 0.49
            box([0.008, 0.028, 0.098], [x, 0.001, 0.009], shell, corner: 0.004)
            box([0.009, 0.004, 0.067], [x, 0.013, -0.002], glow, corner: 0.001)
            for index in 0..<4 {
                box([0.009, 0.012, 0.004], [x, -0.008, -0.020 + Float(index) * 0.014],
                    graphite, corner: 0.001)
            }
            for z in [-0.044, 0.056] as [Float] {
                cylinder(0.0035, 0.003, [x + 0.004 * side, 0, z], alloy, axis: [1, 0, 0])
            }
            // Open rear sight with a central aperture.
            box([0.007, 0.017, 0.018], [side * 0.016, 0.043, 0.057], graphite, corner: 0.002)
            box([0.004, 0.004, 0.006], [side * 0.016, 0.050, 0.066], glow, corner: 0.001)
        }
        box([0.030, 0.006, 0.020], [0, 0.033, 0.057], alloy, corner: 0.002)
        box([0.005, 0.010, 0.009], [0, 0.043, front + 0.025], glow, corner: 0.001)

        switch kind {
        case .pulse:
            cylinder(0.016, 0.076, [0, 0.004, -0.103], alloy)
            cylinder(0.022, 0.023, [0, 0.004, front + 0.010], shell)
            cylinder(0.014, 0.003, [0, 0.004, front - 0.003], glow)
            cylinder(0.009, 0.004, [0, 0.004, front - 0.005], graphite)
        case .flux:
            cylinder(0.012, 0.109, [0, 0.004, -0.118], alloy)
            for side in [-1, 1] as [Float] {
                box([0.011, 0.026, 0.108], [side * 0.024, 0, -0.109], shell, corner: 0.003)
                box([0.005, 0.007, 0.090], [side * 0.024, 0.016, -0.115], glow, corner: 0.001)
                for index in 0..<5 {
                    box([0.013, 0.013, 0.004], [side * 0.024, 0.002, -0.076 - Float(index) * 0.016],
                        graphite, corner: 0.001)
                }
            }
            cylinder(0.018, 0.014, [0, 0.004, front + 0.004], shell)
            cylinder(0.010, 0.003, [0, 0.004, front - 0.006], glow)
        case .nova:
            cylinder(0.029, 0.096, [0, 0.004, -0.109], alloy)
            for index in 0..<4 {
                let z = -0.081 - Float(index) * 0.019
                cylinder(0.035, 0.006, [0, 0.004, z], glow)
                cylinder(0.037, 0.004, [0, 0.004, z + 0.006], graphite)
            }
            for side in [-1, 1] as [Float] {
                box([0.018, 0.044, 0.083], [side * 0.036, 0.003, -0.115], shell, corner: 0.006)
                box([0.010, 0.005, 0.059], [side * 0.036, 0.028, -0.115], glow, corner: 0.001)
            }
            cylinder(0.033, 0.020, [0, 0.004, front + 0.007], shell)
            cylinder(0.024, 0.004, [0, 0.004, front - 0.005], glow)
            cylinder(0.014, 0.005, [0, 0.004, front - 0.007], graphite)
        case .arc:
            box([0.077, 0.047, 0.060], [0, 0.003, -0.077], shell, corner: 0.009)
            cylinder(0.019, 0.064, [0, 0.004, -0.101], alloy)
            for side in [-1, 1] as [Float] {
                for height in [-1, 1] as [Float] {
                    let x = side * 0.029
                    let y = 0.004 + height * 0.020
                    box([0.012, 0.012, 0.065], [x, y, -0.114], graphite, corner: 0.003)
                    box([0.013, 0.013, 0.018], [x, y, front + 0.003], shell, corner: 0.003)
                    box([0.009, 0.009, 0.004], [x, y, front - 0.008], glow, corner: 0.001)
                }
            }
            cylinder(0.015, 0.004, [0, 0.004, front - 0.002], glow)
        }

        root.addChild(flash)
        flash.position = muzzleOffset
        root.addChild(muzzleEmitter)
        muzzleEmitter.position = muzzleOffset
        var halo = UnlitMaterial(color: tint)
        halo.blending = .transparent(opacity: .init(floatLiteral: 0.30))
        let core = ModelEntity(mesh: .generateSphere(radius: 0.011), materials: [white])
        core.scale = SIMD3(1, 1, 2.1)
        core.position.z = -0.012
        flash.addChild(core)
        let flare = ModelEntity(mesh: .generateSphere(radius: 0.023), materials: [halo])
        flare.scale = SIMD3(1, 1, 2.5)
        flare.position.z = -0.022
        flash.addChild(flare)
        for index in 0..<4 {
            let angle = Float(index) * .pi / 4
            let spike = ModelEntity(mesh: .generateBox(size: [0.004, 0.041, 0.008], cornerRadius: 0.001),
                                    materials: [halo])
            spike.orientation = simd_quatf(angle: angle, axis: SIMD3(0, 0, 1))
            spike.position.z = -0.006
            flash.addChild(spike)
        }
        flash.isEnabled = false
    }

    func emitMuzzleParticles(count: Int) {
        ParticleVisuals.burst(muzzleTemplate, count: count, on: muzzleEmitter)
    }

    func clearMuzzleParticles() {
        muzzleEmitter.components.remove(ParticleEmitterComponent.self)
    }
}
