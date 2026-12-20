import XCTest
@testable import VectorARCore

final class GameplayMetricsTests: XCTestCase {
    func testCountsAndPercentiles() {
        var metrics = GameplayMetrics()
        metrics.record("blocked")
        metrics.record("blocked")
        for value in 1...100 { metrics.recordSimulation(milliseconds: Double(value)) }
        metrics.recordRendering(milliseconds: 4)
        metrics.recordRendering(milliseconds: .nan)
        XCTAssertEqual(metrics.counters["blocked"], 2)
        XCTAssertEqual(metrics.simulation.p50, 50)
        XCTAssertEqual(metrics.simulation.p95, 95)
        XCTAssertEqual(metrics.rendering.p95, 4)
        XCTAssertNoThrow(try JSONEncoder().encode(metrics))
    }
}
