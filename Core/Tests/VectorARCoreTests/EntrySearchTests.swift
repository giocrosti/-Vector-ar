import XCTest
@testable import VectorARCore

final class EntrySearchTests: XCTestCase {
    func testSurfacesAndMissingDepth() throws {
        for kind in DroneKind.allCases {
            let r = kind.configuration.radius
            XCTAssertNil(EntrySearch.liveDistance(depth: 1.1, mesh: nil, radius: r))
            XCTAssertNil(EntrySearch.liveDistance(depth: 8, mesh: 1.1, radius: r))
            let d = try XCTUnwrap(EntrySearch.liveDistance(depth: 1.5, mesh: nil, radius: r))
            XCTAssertGreaterThanOrEqual(d, 1)
            XCTAssertEqual(d + r, 1.35, accuracy: 0.001)
            XCTAssertEqual(EntrySearch.liveDistance(depth: 8, mesh: nil, radius: r), 4)
            XCTAssertNil(EntrySearch.liveDistance(depth: nil, mesh: 3, radius: r))
            XCTAssertNil(EntrySearch.liveDistance(depth: .nan, mesh: nil, radius: r))
        }
    }

    func testClockAndCursorOnlyWithVacancy() {
        var search = EntrySearch()
        search.advance(seconds: 9, kinds: [])
        search.advance(seconds: 0.9, kinds: [.titan,.scout])
        XCTAssertEqual(search.stage, .normal)
        XCTAssertEqual(search.distances(tuning: .init()).min(), 2)
        search.advance(seconds: 0.2, kinds: [.titan,.scout])
        XCTAssertEqual(search.stage, .close)
        XCTAssertEqual(search.distances(tuning: .init()).last, 1)
        for _ in 0..<EntrySearch.budget { search.next() }
        XCTAssertEqual(search.cursor, 3)
        search.nextKind()
        XCTAssertEqual(search.kind, .scout)
        search.advance(seconds: 1, kinds: [.titan,.scout])
        XCTAssertEqual(search.stage, .live)
        XCTAssertNil(search.best)
        for i in [2,4,1] { search.consider(index: i, distance: Float(i)) }
        XCTAssertEqual(search.best?.index, 4)
        search.advance(seconds: 0, kinds: [])
        XCTAssertNil(search.kind)
        XCTAssertEqual(search.waiting, 0)
    }
}
