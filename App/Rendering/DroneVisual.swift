import RealityKit
import VectorARCore
import UIKit
import simd

@MainActor
enum DroneVisual {
    private static var templates: [DroneKind: Entity] = [:]
    private static weak var previewModel: Entity?
    private static var previewAppearance: DroneAppearance?

    static func makeScout() -> Entity { make(.scout) }

    /// Meshes and materials are built once per model, then shared by clones.
    static func make(_ kind: DroneKind) -> Entity {
        if let template = templates[kind] { return template.clone(recursive: true) }
        let template = build(kind)
        templates[kind] = template
        return template.clone(recursive: true)
    }

    private static func build(_ kind: DroneKind) -> Entity {
        let root = Entity()
        root.name = kind.rawValue
        let silver = material(UIColor(red: 0.43, green: 0.48, blue: 0.54, alpha: 1), metallic: 0.88, roughness: 0.23)
        let armor = material(UIColor(red: 0.12, green: 0.15, blue: 0.19, alpha: 1), metallic: 0.58, roughness: 0.40)
        let carbon = material(UIColor(red: 0.045, green: 0.055, blue: 0.07, alpha: 1), metallic: 0.25, roughness: 0.52)
        let tint: UIColor = switch kind {
        case .scout: UIColor(red: 1, green: 0.55, blue: 0.12, alpha: 1)
        case .sentinel: UIColor(red: 1, green: 0.30, blue: 0.08, alpha: 1)
        case .titan: UIColor(red: 1, green: 0.13, blue: 0.08, alpha: 1)
        case .phantom: UIColor(red: 0.66, green: 0.28, blue: 1, alpha: 1)
        }
        let edge = material(tint, metallic: 0.58, roughness: 0.29)
        let glow = material(tint, metallic: 0.1, roughness: 0.26, emission: 3.2)
        let lens = material(UIColor(red: 1, green: 0.92, blue: 0.76, alpha: 1), metallic: 0,
                            roughness: 0.21, emission: 2.4)

        func box(_ size: SIMD3<Float>, at point: SIMD3<Float>, _ finish: any Material,
                 yaw: Float = 0, pitch: Float = 0, corner: Float = 0.006, detail: Bool = false) {
            let entity = ModelEntity(mesh: .generateBox(size: size, cornerRadius: corner), materials: [finish])
            entity.position = point
            entity.orientation = simd_quatf(angle: yaw, axis: [0, 1, 0]) * simd_quatf(angle: pitch, axis: [1, 0, 0])
            if detail { entity.name = "detail" }
            root.addChild(entity)
        }

        func ellipsoid(_ size: SIMD3<Float>, at point: SIMD3<Float>, _ finish: any Material) {
            let entity = ModelEntity(mesh: .generateSphere(radius: 1), materials: [finish])
            entity.scale = size * 0.5
            entity.position = point
            root.addChild(entity)
        }

        func barrel(at point: SIMD3<Float>, radius: Float, length: Float) {
            let casing = ModelEntity(mesh: .generateCylinder(height: length, radius: radius), materials: [silver])
            casing.orientation = simd_quatf(angle: .pi / 2, axis: [1, 0, 0])
            casing.position = point
            root.addChild(casing)
            let aperture = ModelEntity(mesh: .generateCylinder(height: 0.007, radius: radius * 0.75), materials: [carbon])
            aperture.orientation = casing.orientation
            aperture.position = point - SIMD3(0, 0, length * 0.51)
            root.addChild(aperture)
            let emitter = ModelEntity(mesh: .generateSphere(radius: radius * 0.45), materials: [glow])
            emitter.position = aperture.position - SIMD3(0, 0, 0.004)
            root.addChild(emitter)
        }

        func thruster(at point: SIMD3<Float>, radius: Float, height: Float, index: Int) {
            let shell = ModelEntity(mesh: .generateCylinder(height: height, radius: radius * 1.18), materials: [silver])
            shell.position = point
            root.addChild(shell)
            let band = ModelEntity(mesh: .generateCylinder(height: height * 0.24, radius: radius * 1.22), materials: [glow])
            band.position = point - SIMD3(0, height * 0.32, 0)
            root.addChild(band)
            let recess = ModelEntity(mesh: .generateCylinder(height: 0.005, radius: radius * 1.05), materials: [carbon])
            recess.position = point + SIMD3(0, height * 0.51, 0)
            root.addChild(recess)

            let rotor = Entity()
            rotor.name = "rotor\(index)"
            rotor.position = recess.position + SIMD3(0, 0.004, 0)
            var diskMaterial = UnlitMaterial(color: tint)
            diskMaterial.blending = .transparent(opacity: .init(floatLiteral: 0.32))
            let disk = ModelEntity(mesh: .generateCylinder(height: 0.003, radius: radius), materials: [diskMaterial])
            rotor.addChild(disk)
            var bladeMaterial = UnlitMaterial(color: UIColor(white: 0.85, alpha: 1))
            bladeMaterial.blending = .transparent(opacity: .init(floatLiteral: 0.35))
            for bladeIndex in 0..<3 {
                let angle = Float(bladeIndex) * 2 * .pi / 3
                let blade = ModelEntity(mesh: .generateBox(size: [radius * 0.88, 0.002, radius * 0.22], cornerRadius: 0.001), materials: [bladeMaterial])
                blade.position = [cos(angle) * radius * 0.50, 0.002, sin(angle) * radius * 0.50]
                blade.orientation = simd_quatf(angle: -angle + 0.42, axis: [0, 1, 0])
                rotor.addChild(blade)
            }
            let hub = ModelEntity(mesh: .generateSphere(radius: radius * 0.23), materials: [edge])
            hub.scale = [1, 0.42, 1]
            rotor.addChild(hub)
            root.addChild(rotor)

            let exhaust = Entity()
            exhaust.name = "motorTrail\(index)"
            exhaust.position = point - SIMD3(0, height * 0.6, 0)
            var emitter = ParticleEmitterComponent()
            emitter.emitterShape = .sphere
            emitter.emitterShapeSize = SIMD3(repeating: radius * 0.40)
            emitter.birthDirection = .local
            emitter.emissionDirection = [0, -1, 0]
            emitter.particlesInheritTransform = false
            emitter.speed = 0.50
            emitter.speedVariation = 0.14
            emitter.mainEmitter.birthRate = 11
            emitter.mainEmitter.size = radius * 0.26
            emitter.mainEmitter.lifeSpan = 0.30
            emitter.mainEmitter.sizeMultiplierAtEndOfLifespan = 0.6
            emitter.mainEmitter.blendMode = .additive
            emitter.mainEmitter.color = .evolving(start: .single(tint), end: .single(tint.withAlphaComponent(0)))
            emitter.isEmitting = false
            exhaust.components.set(emitter)
            root.addChild(exhaust)
        }

        func vents(x: Float, y: Float, z: Float, count: Int) {
            for index in 0..<count {
                let offset = Float(index) * 0.012 - Float(count - 1) * 0.006
                box([0.008, 0.004, 0.036], at: [x + offset, y, z], carbon, corner: 0.001, detail: true)
            }
        }

        switch kind {
        case .scout:
            ellipsoid([0.205, 0.10, 0.175], at: .zero, armor)
            box([0.16, 0.042, 0.135], at: [0, 0.037, 0.005], silver, pitch: -0.10, corner: 0.018)
            box([0.10, 0.029, 0.023], at: [0, 0.006, -0.085], carbon, corner: 0.006)
            box([0.074, 0.012, 0.007], at: [0, 0.007, -0.099], glow, corner: 0.002)
            for (index, side) in ([-1, 1] as [Float]).enumerated() {
                box([0.10, 0.028, 0.06], at: [side * 0.11, 0, 0.012], silver, yaw: side * 0.36, corner: 0.009)
                box([0.073, 0.009, 0.016], at: [side * 0.12, 0.017, 0.011], glow, yaw: side * 0.36, corner: 0.003)
                thruster(at: [side * 0.142, 0.012, 0.018], radius: 0.036, height: 0.038, index: index)
            }
            barrel(at: [0, -0.025, -0.073], radius: 0.014, length: 0.054)
            vents(x: 0, y: 0.060, z: 0.028, count: 4)

        case .sentinel:
            ellipsoid([0.23, 0.12, 0.20], at: .zero, armor)
            box([0.17, 0.054, 0.15], at: [0, 0.049, 0.014], silver, pitch: -0.08, corner: 0.014)
            box([0.15, 0.03, 0.027], at: [0, 0.018, -0.097], carbon, corner: 0.006)
            for side in [-1, 1] as [Float] {
                box([0.055, 0.013, 0.008], at: [side * 0.040, 0.022, -0.113], glow, corner: 0.002)
                box([0.05, 0.018, 0.125], at: [side * 0.095, 0.060, 0.013], edge, yaw: side * 0.10)
                barrel(at: [side * 0.060, -0.023, -0.10], radius: 0.017, length: 0.072)
            }
            for (index, point) in [SIMD3<Float>(-0.155, 0.012, -0.095), [0.155, 0.012, -0.095], [-0.155, 0.012, 0.095], [0.155, 0.012, 0.095]].enumerated() {
                box([0.093, 0.028, 0.063], at: point * SIMD3(0.82, 0, 0.83), silver, yaw: index.isMultiple(of: 2) ? 0.42 : -0.42)
                thruster(at: point, radius: 0.040, height: 0.040, index: index)
            }
            vents(x: 0, y: 0.077, z: 0.041, count: 6)

        case .titan:
            ellipsoid([0.36, 0.15, 0.27], at: .zero, armor)
            box([0.29, 0.082, 0.205], at: [0, 0.062, 0.005], silver, pitch: -0.06, corner: 0.022)
            box([0.16, 0.037, 0.037], at: [0, 0.017, -0.139], carbon, corner: 0.008)
            box([0.13, 0.016, 0.012], at: [0, 0.017, -0.161], glow, corner: 0.003)
            ellipsoid([0.04, 0.032, 0.015], at: [0, 0.016, -0.170], lens)
            for side in [-1, 1] as [Float] {
                box([0.075, 0.105, 0.195], at: [side * 0.166, 0.014, 0], armor, yaw: side * 0.16, corner: 0.014)
                box([0.052, 0.079, 0.155], at: [side * 0.188, 0.025, 0.015], edge, yaw: side * 0.20, corner: 0.012)
                box([0.010, 0.019, 0.13], at: [side * 0.217, 0.055, 0.018], glow, corner: 0.004)
                barrel(at: [side * 0.104, -0.037, -0.128], radius: 0.027, length: 0.095)
                vents(x: side * 0.070, y: 0.105, z: 0.031, count: 4)
            }
            for (index, point) in [SIMD3<Float>(-0.205, 0.002, -0.105), [0.205, 0.002, -0.105], [-0.205, 0.002, 0.105], [0.205, 0.002, 0.105]].enumerated() {
                thruster(at: point, radius: 0.047, height: 0.043, index: index)
            }

        case .phantom:
            ellipsoid([0.14, 0.075, 0.245], at: .zero, armor)
            box([0.083, 0.027, 0.17], at: [0, 0.029, -0.015], silver, pitch: -0.09, corner: 0.013)
            box([0.051, 0.014, 0.009], at: [0, 0.005, -0.126], glow, corner: 0.003)
            for (index, side) in ([-1, 1] as [Float]).enumerated() {
                box([0.18, 0.025, 0.066], at: [side * 0.103, 0.003, 0.002], armor, yaw: side * 0.70, corner: 0.012)
                box([0.135, 0.013, 0.022], at: [side * 0.112, 0.018, -0.011], silver, yaw: side * 0.70, corner: 0.004)
                box([0.108, 0.009, 0.015], at: [side * 0.104, 0.022, 0.037], glow, yaw: -side * 0.60, corner: 0.002)
                thruster(at: [side * 0.148, 0.005, 0.054], radius: 0.030, height: 0.028, index: index)
            }
            barrel(at: [0, -0.018, -0.099], radius: 0.011, length: 0.052)
        }
        if kind.configuration.shield > 0 { addShield(to: root, radius: kind.configuration.radius * 1.06) }
        addSmoke(to: root)
        addDamageSparks(to: root)
        return root
    }

    private static func material(_ color: UIColor, metallic: Float, roughness: Float, emission: Float = 0) -> PhysicallyBasedMaterial {
        var result = PhysicallyBasedMaterial()
        result.baseColor = .init(tint: color)
        result.metallic = .init(floatLiteral: metallic)
        result.roughness = .init(floatLiteral: roughness)
        if emission > 0 {
            result.emissiveColor = .init(color: color)
            result.emissiveIntensity = emission
        }
        return result
    }

    private static func addSmoke(to root: Entity) {
        let smoke = Entity()
        smoke.name = "damageSmoke"
        smoke.position = [0.025, 0.055, 0.060]
        var emitter = ParticleEmitterComponent()
        emitter.emitterShape = .sphere
        emitter.emitterShapeSize = [0.035, 0.035, 0.035]
        emitter.birthDirection = .world
        emitter.emissionDirection = [0, 1, 0]
        emitter.particlesInheritTransform = false
        emitter.speed = 0.32
        emitter.speedVariation = 0.16
        emitter.mainEmitter.birthRate = 14
        emitter.mainEmitter.size = 0.032
        emitter.mainEmitter.lifeSpan = 0.80
        emitter.mainEmitter.sizeMultiplierAtEndOfLifespan = 2.6
        emitter.mainEmitter.color = .evolving(start: .single(UIColor(white: 0.27, alpha: 0.65)),
                                              end: .single(UIColor(white: 0.16, alpha: 0)))
        emitter.isEmitting = false
        smoke.components.set(emitter)
        root.addChild(smoke)
    }

    private static func addDamageSparks(to root: Entity) {
        let sparks = Entity()
        sparks.name = "damageSparks"
        sparks.position = [0.045, 0.045, 0.04]
        var emitter = ParticleVisuals.sparks(color: .systemOrange, size: 0.008, speed: 0.55, lifetime: 0.28)
        emitter.mainEmitter.birthRate = 9
        sparks.components.set(emitter)
        root.addChild(sparks)
    }

    private static func addShield(to root: Entity, radius: Float) {
        let shield = Entity()
        shield.name = "shield"
        let blue = UIColor(red: 0.24, green: 0.72, blue: 1, alpha: 1)
        var glass = UnlitMaterial(color: blue)
        glass.blending = .transparent(opacity: .init(floatLiteral: 0.12))
        shield.addChild(ModelEntity(mesh: .generateSphere(radius: radius), materials: [glass]))
        var line = UnlitMaterial(color: blue)
        line.blending = .transparent(opacity: .init(floatLiteral: 0.56))
        let segmentMesh = MeshResource.generateBox(size: [radius * 0.30, 0.009, 0.008], cornerRadius: 0.002)
        for index in 0..<18 {
            let angle = Float(index) * 2 * .pi / 18
            let segment = ModelEntity(mesh: segmentMesh, materials: [line])
            segment.position = [sin(angle) * radius, 0, cos(angle) * radius]
            segment.orientation = simd_quatf(angle: angle, axis: [0, 1, 0])
            shield.addChild(segment)
        }
        root.addChild(shield)

        let ripple = Entity()
        ripple.name = "shieldRipple"
        let bright = UnlitMaterial(color: UIColor(red: 0.76, green: 0.98, blue: 1, alpha: 1))
        let ringRadius = radius * 0.28
        let arc = MeshResource.generateBox(size: [ringRadius, 0.009, 0.006], cornerRadius: 0.002)
        for index in 0..<6 {
            let angle = (Float(index) + 0.5) * 2 * .pi / 6
            let segment = ModelEntity(mesh: arc, materials: [bright])
            let apothem = ringRadius * cos(.pi / 6)
            segment.position = [cos(angle) * apothem, sin(angle) * apothem, 0]
            segment.orientation = simd_quatf(angle: angle + .pi / 2, axis: [0, 0, 1])
            ripple.addChild(segment)
        }
        ripple.isEnabled = false
        root.addChild(ripple)
    }

    // The menu still uses this simple API. Its appearance is cached as well.
    static func animate(_ model: Entity, elapsed: Float, reduceEffects: Bool) {
        if previewModel !== model {
            previewModel = model
            previewAppearance = DroneAppearance(model: model)
        }
        previewAppearance?.animateRotors(elapsed: elapsed, active: !reduceEffects)
    }

    static func setShield(_ model: Entity, active: Bool) { model.findEntity(named: "shield")?.isEnabled = active }
    static func setDetail(_ model: Entity, enabled: Bool) {
        for child in model.children where child.name == "detail" { child.isEnabled = enabled }
    }
}
