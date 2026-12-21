import XCTest
import simd
import VectorARCore

final class BallisticsTests: XCTestCase {
    func testMissingTriggerUsesRealRadiusAndNeverCrossesSurface() throws {
        let entry = try XCTUnwrap(ArenaCollision.raySphere(origin: .zero, direction: [0, 0, -1],
            center: [0, 0, -3], radius: 0.2, maxDistance: 30))
        XCTAssertEqual(entry, 2.8, accuracy: 0.0001)
        XCTAssertTrue(Ballistics.precedesSurface(entry: entry, surface: nil))
        XCTAssertTrue(Ballistics.precedesSurface(entry: entry, surface: 3))
        XCTAssertFalse(Ballistics.precedesSurface(entry: entry, surface: 2.79))
        XCTAssertFalse(Ballistics.precedesSurface(entry: entry, surface: entry))
        XCTAssertFalse(Ballistics.precedesSurface(entry: .nan, surface: nil))
        XCTAssertNil(ArenaCollision.raySphere(origin: .zero, direction: [0, 0, -1],
            center: [0.21, 0, -3], radius: 0.2, maxDistance: 30))
    }

    let forward = SIMD3<Float>(0, 0, -1)

    func testAssistNarrowsWithDistanceAndAim() {
        let offset = SIMD3<Float>(0.16, 0, -3)
        XCTAssertNotNil(Ballistics.assistAngle(to: offset, forward: forward, degrees: 4, aiming: false))
        XCTAssertNil(Ballistics.assistAngle(to: offset, forward: forward, degrees: 4, aiming: true))
        XCTAssertNil(Ballistics.assistAngle(to: offset * 3, forward: forward, degrees: 4, aiming: false))
        XCTAssertNil(Ballistics.assistAngle(to: offset, forward: forward, degrees: 0, aiming: false))
    }

    func testArcAndFluxSpread() {
        let arc = Ballistics.rays(for: .arc, forward: forward, aiming: false, phase: 0, sample: 1)
        XCTAssertEqual(arc.count, 7)
        XCTAssertEqual(arc.first, forward)
        XCTAssertLessThan(WeaponKind.arc.configuration.damageMultiplier(at: 7), 1)
        let flux = Ballistics.rays(for: .flux, forward: forward, aiming: true, phase: 0, sample: 1)
        XCTAssertEqual(flux.count, 1)
        XCTAssertGreaterThan(simd_dot(flux[0], forward), 0.9998)
    }
}
