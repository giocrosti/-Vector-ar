import Foundation
import simd
import VectorARCore

/// Mutable per-drone behavior and steering. The AR session validates each proposed move.
struct DroneAutonomy {
    private(set) var health: Float = 1
    private(set) var brain = DroneBehavior()
    private(set) var motion = DroneMotion()
    private(set) var route: [SIMD3<Float>] = []
    private var plannedPlayerPosition: SIMD3<Float>?
    var nextPlanTime = 0.0
    private var hitPending = false
    private var lastUpdate = 0.0
    private var lastSeen = -Double.infinity

    var state: DroneState { brain.state }

    mutating func updateHealth(_ fraction: Float, wasHit: Bool = false) {
        health = min(1, max(0, fraction))
        hitPending = hitPending || wasHit
    }

    mutating func update(now: Double, distance: Float, lineOfSight: Bool) -> (DroneDecision, Float) {
        let delta = lastUpdate == 0 ? 0.09 : min(0.20, max(0.02, now - lastUpdate))
        lastUpdate = now
        if lineOfSight { lastSeen = now }
        let previous = brain.state
        let decision = brain.update(deltaTime: Float(delta), spawned: true, health: health,
                                    lineOfSight: lineOfSight || now - lastSeen < 0.24, distanceToPlayer: distance,
                                    hasPath: !route.isEmpty, wasHit: hitPending, trackingSafe: true)
        hitPending = false
        if previous != decision.state && decision.wantsPath {
            if decision.state == .evade || decision.state == .search { clearRoute() }
            nextPlanTime = 0
        } else if decision.speed == 0 {
            clearRoute()
        }
        return (decision, Float(delta))
    }

    mutating func setRoute(_ path: [SIMD3<Float>], player: SIMD3<Float>) {
        route = path
        plannedPlayerPosition = player
    }

    mutating func replanIfPlayerMoved(_ player: SIMD3<Float>) {
        guard [.search, .reposition, .evade, .engage, .reload].contains(state), let plannedPlayerPosition,
              simd_distance(plannedPlayerPosition, player) > 0.9 else { return }
        clearRoute()
        nextPlanTime = 0
    }

    mutating func clearRoute() {
        route.removeAll(keepingCapacity: true)
        plannedPlayerPosition = nil
        motion.stop()
    }

    mutating func propose(from position: SIMD3<Float>, speed: Float, deltaTime: Float,
                          radius: Float, otherDrones: [DroneObstacle]) -> SIMD3<Float>? {
        while let waypoint = route.first, simd_distance(position, waypoint) < 0.055 {
            route.removeFirst()
        }
        guard let waypoint = route.first, speed > 0 else { motion.stop(); return nil }
        return motion.proposedPosition(from: position, towards: waypoint, deltaTime: deltaTime,
                                       speed: speed, acceleration: 1.8, radius: radius, otherDrones: otherDrones)
    }
}
