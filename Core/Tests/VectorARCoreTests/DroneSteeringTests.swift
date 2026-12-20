import XCTest
import simd
import VectorARCore

final class DroneSteeringTests: XCTestCase {
    func testSpawnRingAndSlots() {
        let points = DroneSteering.spawnCandidates(player: .zero, forward: [0,0,-1], floorHeight: -1, seed: 1)
        XCTAssertEqual(Set(points.map { ($0.x > 0 ? 1 : 0) + ($0.z > 0 ? 2 : 0) }).count, 4)
        var used = Set<Int>()
        for (id, kind) in DroneKind.allCases.enumerated() {
            var drone = DroneSteering(kind: kind, id: id, position: [0,0,-4])
            let intent = drone.plan(deltaTime: 1 / 60, player: .zero, floorHeight: -1,
                                    occupiedSlots: used, aimedAt: false, wasHit: false, difficulty: .normal)
            XCTAssertTrue(used.insert(drone.slot ?? -1).inserted)
            XCTAssertTrue((-0.7...0.5).contains(intent.goal.y))
        }
    }

    func testSteeringLimitsAndRecovery() {
        var drone = DroneSteering(kind: .scout, id: 1, position: [0,0,-6])
        let first = drone.proposedPosition(towards: [3,0,-6], deltaTime: 1 / 60)
        XCTAssertLessThanOrEqual(simd_length(first - drone.position), 7.51 / 3600)
        var recovery = false
        for _ in 0..<110 {
            let plan = drone.plan(deltaTime: 1 / 60, player: .zero, floorHeight: nil,
                                  occupiedSlots: [], aimedAt: false, wasHit: false, difficulty: .normal)
            if plan.recovering { recovery = true }
        }
        XCTAssertTrue(recovery)
        drone.teleport(to: .zero)
        XCTAssertEqual(drone.position, [0,0,-6])
    }
}
