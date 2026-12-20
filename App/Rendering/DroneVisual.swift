import RealityKit
import VectorARCore
import UIKit
import simd

@MainActor
enum DroneVisual {
    static func makeScout() -> Entity { make(.scout) }

    static func make(_ kind: DroneKind) -> Entity {
        let root = Entity()
        root.name = kind.rawValue
        let metal = SimpleMaterial(color: UIColor(white: 0.26, alpha: 1), roughness: 0.26, isMetallic: true)
        let armor = SimpleMaterial(color: UIColor(red: 0.08, green: 0.10, blue: 0.13, alpha: 1), roughness: 0.38, isMetallic: true)
        let tint: UIColor = switch kind {
        case .scout: .cyan
        case .sentinel: .systemOrange
        case .titan: UIColor(red: 0.9, green: 0.25, blue: 0.13, alpha: 1)
        case .phantom: .systemPurple
        }
        let glow = UnlitMaterial(color: tint)

        func box(_ size: SIMD3<Float>, at position: SIMD3<Float>, material: any Material, yaw: Float = 0, corner: Float = 0.005) {
            let entity = ModelEntity(mesh: .generateBox(size: size, cornerRadius: corner), materials: [material])
            entity.position = position
            entity.orientation = simd_quatf(angle: yaw, axis: SIMD3(0, 1, 0))
            root.addChild(entity)
        }

        func thruster(at position: SIMD3<Float>, radius: Float, height: Float, index: Int) {
            let casing = ModelEntity(mesh: .generateCylinder(height: height, radius: radius), materials: [metal])
            casing.position = position
            root.addChild(casing)
            let ring = ModelEntity(mesh: .generateCylinder(height: 0.004, radius: radius * 0.72), materials: [glow])
            ring.position = position + SIMD3(0, height * 0.5 + 0.003, 0)
            root.addChild(ring)
            let rotor = ModelEntity(mesh: .generateBox(size: [radius * 1.65, 0.004, radius * 0.22], cornerRadius: 0.001), materials: [armor])
            rotor.position = ring.position + SIMD3(0, 0.004, 0)
            rotor.name = "rotor\(index)"
            root.addChild(rotor)
        }

        switch kind {
        case .scout:
            box([0.19, 0.075, 0.135], at: .zero, material: metal, corner: 0.016)
            box([0.11, 0.026, 0.085], at: [0, 0.049, 0.012], material: armor)
            box([0.08, 0.014, 0.012], at: [0, 0.005, -0.072], material: glow)
            for (index, side) in ([-1, 1] as [Float]).enumerated() {
                box([0.09, 0.021, 0.05], at: [side * 0.12, 0, 0.01], material: armor, yaw: side * 0.25)
                thruster(at: [side * 0.14, 0.01, 0.02], radius: 0.035, height: 0.032, index: index)
            }
        case .sentinel:
            box([0.205, 0.09, 0.19], at: .zero, material: metal, corner: 0.018)
            box([0.15, 0.032, 0.11], at: [0, 0.06, 0], material: armor)
            box([0.15, 0.014, 0.012], at: [0, 0.01, -0.10], material: glow)
            for (index, point) in [SIMD3<Float>(-0.155, 0.012, -0.095), [0.155, 0.012, -0.095], [-0.155, 0.012, 0.095], [0.155, 0.012, 0.095]].enumerated() {
                box([0.075, 0.027, 0.05], at: point * SIMD3(0.82, 0, 0.9), material: armor, yaw: index.isMultiple(of: 2) ? 0.35 : -0.35)
                thruster(at: point, radius: 0.043, height: 0.036, index: index)
            }
        case .titan:
            box([0.30, 0.105, 0.23], at: .zero, material: armor, corner: 0.018)
            box([0.255, 0.05, 0.19], at: [0, 0.075, 0], material: metal, corner: 0.012)
            box([0.23, 0.023, 0.025], at: [0, 0.012, -0.13], material: glow)
            for side in [-1, 1] as [Float] {
                box([0.058, 0.095, 0.17], at: [side * 0.18, 0, 0], material: metal, yaw: side * 0.13)
            }
            for (index, point) in [SIMD3<Float>(-0.195, 0.015, -0.11), [0.195, 0.015, -0.11], [-0.195, 0.015, 0.11], [0.195, 0.015, 0.11]].enumerated() {
                thruster(at: point, radius: 0.047, height: 0.044, index: index)
            }
            let shield = Entity()
            shield.name = "shield"
            var shieldMaterial = UnlitMaterial(color: .cyan)
            shieldMaterial.blending = .transparent(opacity: .init(floatLiteral: 0.45))
            for index in 0..<12 {
                let angle = Float(index) * 2 * .pi / 12
                let segment = ModelEntity(mesh: .generateBox(size: [0.105, 0.009, 0.009], cornerRadius: 0.002), materials: [shieldMaterial])
                segment.position = [sin(angle) * 0.285, 0, cos(angle) * 0.285]
                segment.orientation = simd_quatf(angle: angle, axis: SIMD3(0, 1, 0))
                shield.addChild(segment)
            }
            root.addChild(shield)
        case .phantom:
            box([0.105, 0.048, 0.21], at: .zero, material: armor, corner: 0.012)
            box([0.06, 0.021, 0.095], at: [0, 0.035, -0.02], material: metal)
            box([0.059, 0.011, 0.012], at: [0, 0, -0.11], material: glow)
            for (index, side) in ([-1, 1] as [Float]).enumerated() {
                box([0.135, 0.016, 0.048], at: [side * 0.105, 0, -0.025], material: metal, yaw: side * 0.63)
                box([0.092, 0.013, 0.025], at: [side * 0.1, 0, 0.068], material: glow, yaw: -side * 0.7)
                thruster(at: [side * 0.145, 0, 0.04], radius: 0.026, height: 0.023, index: index)
            }
        }
        return root
    }

    static func animate(_ model: Entity, elapsed: Float, reduceEffects: Bool) {
        guard !reduceEffects else { return }
        for (index, child) in model.children.filter({ $0.name.hasPrefix("rotor") }).enumerated() {
            child.orientation = simd_quatf(angle: elapsed * (index.isMultiple(of: 2) ? 11 : -11), axis: [0, 1, 0])
        }
    }

    static func setShield(_ model: Entity, active: Bool) {
        model.findEntity(named: "shield")?.isEnabled = active
    }

    static func setDetail(_ model: Entity, enabled: Bool) {
        for child in model.children where child.name.hasPrefix("rotor") { child.isEnabled = enabled }
    }
}
