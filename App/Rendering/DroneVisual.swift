import RealityKit
import UIKit

@MainActor
enum DroneVisual {
    static func makeScout() -> Entity {
        let root = Entity()
        let metal = SimpleMaterial(color: UIColor(white: 0.22, alpha: 1), roughness: 0.3, isMetallic: true)
        let dark = SimpleMaterial(color: UIColor(white: 0.07, alpha: 1), roughness: 0.45, isMetallic: true)
        let glow = UnlitMaterial(color: .cyan)
        func part(_ mesh: MeshResource, _ material: any Material, _ position: SIMD3<Float>) -> ModelEntity {
            let entity = ModelEntity(mesh: mesh, materials: [material])
            entity.position = position
            root.addChild(entity)
            return entity
        }
        part(.generateBox(size: [0.20, 0.09, 0.16], cornerRadius: 0.025), metal, .zero)
        part(.generateBox(size: [0.12, 0.035, 0.10], cornerRadius: 0.015), dark, [0, 0.057, 0])
        // Forward is local -Z; the controller orients the root toward the player.
        part(.generateBox(size: [0.10, 0.018, 0.012], cornerRadius: 0.005), glow, [0, 0.006, -0.084])
        for side in [-1.0, 1.0] as [Float] {
            part(.generateBox(size: [0.08, 0.025, 0.055], cornerRadius: 0.01), dark, [side * 0.125, 0, 0])
            part(.generateCylinder(height: 0.035, radius: 0.04), metal, [side * 0.14, 0.02, 0])
            part(.generateCylinder(height: 0.004, radius: 0.025), glow, [side * 0.14, 0.04, 0])
        }
        return root
    }
}
