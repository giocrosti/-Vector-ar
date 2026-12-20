import Foundation
import RealityKit
import simd
import VectorARCore

@MainActor
final class ActiveDrone {
    let id: Int
    let kind: DroneKind
    let radius: Float
    let anchor: AnchorEntity
    let model: Entity
    var position: SIMD3<Float>
    var autonomy = DroneAutonomy()
    var isPlanning = false
    var visible = true

    init(logical: MatchDrone, position: SIMD3<Float>, view: ARView) {
        id = logical.id
        kind = logical.kind
        radius = logical.radius
        self.position = position
        anchor = AnchorEntity(world: SIMD3<Float>.zero)
        model = DroneVisual.make(logical.kind)
        anchor.addChild(model)
        view.scene.addAnchor(anchor)
        model.setPosition(position, relativeTo: nil)
        autonomy.updateHealth(logical.health / max(1, logical.maxHealth))
    }

    func remove() { anchor.removeFromParent() }

    func updateVisibility(camouflaged: Bool) {
        visible = !camouflaged
        model.isEnabled = visible
    }

    func orient(toward camera: SIMD3<Float>, previous: SIMD3<Float>, deltaTime: Float) {
        model.setPosition(position, relativeTo: nil)
        let facing = SIMD3<Float>(camera.x - position.x, 0, camera.z - position.z)
        guard simd_length_squared(facing) > 0.001 else { return }
        let axis = simd_normalize(facing)
        let yaw = atan2(-axis.x, -axis.z)
        let sideways = SIMD3<Float>(-axis.z, 0, axis.x)
        let travel = simd_dot(position - previous, sideways) / max(0.02, deltaTime)
        let roll = max(-0.2, min(0.2, travel * 0.25))
        let desired = simd_quatf(angle: yaw, axis: SIMD3(0, 1, 0)) * simd_quatf(angle: roll, axis: SIMD3(0, 0, 1))
        model.orientation = simd_slerp(model.orientation, desired, min(1, deltaTime * 6))
    }

    var label: String {
        switch autonomy.state {
        case .spawn: "Generazione"
        case .patrol: "Pattuglia"
        case .search: "Ricerca"
        case .engage: "Attacco"
        case .evade: "Evasione"
        case .reposition: "Riposizionamento"
        case .reload: "Ricarica"
        case .damaged: "Danneggiato"
        case .destroyed: "Distrutto"
        }
    }
}
