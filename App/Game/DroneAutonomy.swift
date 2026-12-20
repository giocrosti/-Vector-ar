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
    private var needsReplan = true
    var acceleration: Float = 2.8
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
        let delta = lastUpdate == 0 ? SimulationClock.step : min(0.05, max(0, now - lastUpdate))
        lastUpdate = now
        if lineOfSight { lastSeen = now }
        let previous = brain.state
        let decision = brain.update(deltaTime: Float(delta), spawned: true, health: health,
                                    lineOfSight: lineOfSight || now - lastSeen < 0.24, distanceToPlayer: distance,
                                    hasPath: !route.isEmpty, wasHit: hitPending, trackingSafe: true)
        hitPending = false
        if previous != decision.state && decision.wantsPath {
            // Finish already selected safe motion while the planner extends it.
            needsReplan = true
            nextPlanTime = 0
        } else if decision.speed == 0 {
            clearRoute()
        }
        return (decision, Float(delta))
    }

    /// Ask for the next route before braking at the current destination.
    func continuationStart(from position: SIMD3<Float>) -> SIMD3<Float>? {
        guard let destination = route.last else { return nil }
        let lookahead: Float = needsReplan ? 1.2 : 0.85
        var previous = position
        var remaining: Float = 0
        for waypoint in route {
            remaining += simd_distance(previous, waypoint)
            if remaining > lookahead { return nil }
            previous = waypoint
        }
        return destination
    }

    /// The current route may have advanced while this extension was computed.
    @discardableResult
    mutating func appendRoute(_ path: [SIMD3<Float>], player: SIMD3<Float>, startingAt start: SIMD3<Float>,
                              from position: SIMD3<Float>) -> Bool {
        guard !path.isEmpty, simd_distance(route.last ?? position, start) < 0.08 else { return false }
        route.append(contentsOf: path)
        plannedPlayerPosition = player
        needsReplan = false
        return true
    }

    mutating func replanIfPlayerMoved(_ player: SIMD3<Float>) {
        guard !needsReplan, [.search, .reposition, .evade, .engage, .reload].contains(state), let plannedPlayerPosition,
              simd_distance(plannedPlayerPosition, player) > 0.9 else { return }
        needsReplan = true
        nextPlanTime = 0
    }

    mutating func clearRoute() {
        route.removeAll(keepingCapacity: true)
        plannedPlayerPosition = nil
        needsReplan = true
        nextPlanTime = 0
        motion.stop()
    }

    mutating func propose(from position: SIMD3<Float>, speed: Float, deltaTime: Float,
                          radius: Float, otherDrones: [DroneObstacle]) -> SIMD3<Float>? {
        while let waypoint = route.first, simd_distance(position, waypoint) < 0.035 {
            route.removeFirst()
        }
        guard let waypoint = route.first, speed > 0 else { motion.stop(); return nil }
        let candidate = motion.proposedPosition(from: position, towards: waypoint, deltaTime: deltaTime,
                                               speed: speed, acceleration: acceleration, radius: radius, otherDrones: otherDrones,
                                               continuingTowards: route.dropFirst().first)
        if candidate == position {
            // Separation may have changed since path planning. Try a new route
            // instead of repeatedly attempting the same obstructed step.
            clearRoute()
            return nil
        }
        return candidate
    }
}
