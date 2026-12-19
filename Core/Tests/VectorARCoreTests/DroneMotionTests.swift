import XCTest
import VectorARCore

final class DroneMotionTests: XCTestCase {
    private typealias P = SIMD3<Float>

    func testAcceleratesBrakesAndArrivesWithoutOvershoot() {
        var motion = DroneMotion()
        let goal = P(10, 0, 0)
        func step(_ from: P, speed: Float) -> P {
            motion.proposedPosition(from: from, towards: goal, deltaTime: 0.1,
                                    speed: speed, acceleration: 2, radius: 0.2, otherDrones: [])
        }
        let first = step(.zero, speed: 1)
        let second = step(first, speed: 1)
        let brake = step(second, speed: 0)
        let stop = step(brake, speed: 0)
        XCTAssertEqual(first.x, 0.01, accuracy: 1e-6)
        XCTAssertEqual(second.x - first.x, 0.03, accuracy: 1e-6)
        XCTAssertGreaterThan(brake.x, second.x)
        XCTAssertLessThan(stop.x - brake.x, brake.x - second.x)
        XCTAssertEqual(step(stop, speed: 0), stop)

        motion.stop()
        let nearby = P(0.1, 0, 0)
        XCTAssertEqual(motion.proposedPosition(from: .zero, towards: nearby, deltaTime: 2,
                                               speed: 1, acceleration: 1, radius: 0.2, otherDrones: []), nearby)
    }

    func test08TwoDronesCannotIntersectEvenWithSimultaneousConvergingMoves() {
        var left = DroneMotion()
        var right = DroneMotion()
        var p = P(-1, 0, 0)
        var q = P(1, 0, 0)
        let radius: Float = 0.25
        let crossing = left.proposedPosition(from: p, towards: P(2, 0, 0), deltaTime: 1,
                                             speed: 8, acceleration: 12, radius: radius,
                                             otherDrones: [DroneObstacle(center: q, radius: radius)])
        XCTAssertEqual(crossing, p)

        var moved = false
        for _ in 0..<20 {
            // Both proposals use the same positions, as in a simultaneous update.
            let nextP = left.proposedPosition(from: p, towards: P(2, 0, 0), deltaTime: 0.2,
                                              speed: 4, acceleration: 8, radius: radius,
                                              otherDrones: [DroneObstacle(center: q, radius: radius)])
            let nextQ = right.proposedPosition(from: q, towards: P(-2, 0, 0), deltaTime: 0.2,
                                               speed: 4, acceleration: 8, radius: radius,
                                               otherDrones: [DroneObstacle(center: p, radius: radius)])
            moved = moved || nextP != p || nextQ != q
            XCTAssertGreaterThan(nextQ.x - nextP.x, 2 * radius)
            p = nextP
            q = nextQ
        }
        XCTAssertTrue(moved)
        left.stop()
        let away = left.proposedPosition(from: p, towards: p - P(1, 0, 0), deltaTime: 0.2,
                                         speed: 1, acceleration: 2, radius: radius,
                                         otherDrones: [DroneObstacle(center: q, radius: radius)])
        XCTAssertLessThan(away.x, p.x)
    }

    func testRejectsUnsafeInitialSeparationAndInvalidObstacle() {
        var motion = DroneMotion()
        let target = P(1, 0, 0)
        for obstacle in [DroneObstacle(center: P(0.1, 0, 0), radius: 0.2),
                         DroneObstacle(center: P(.nan, 0, 0), radius: 0.2)] {
            XCTAssertEqual(motion.proposedPosition(from: .zero, towards: target, deltaTime: 0.5,
                                                   speed: 1, acceleration: 1, radius: 0.2,
                                                   otherDrones: [obstacle]), .zero)
        }
        XCTAssertEqual(motion.proposedPosition(from: .zero, towards: target, deltaTime: 0.5,
                                               speed: -1, acceleration: 1, radius: 0.2, otherDrones: []), .zero)
    }
}
