import XCTest
import VectorARCore

final class SoundDesignTests: XCTestCase {
    func testEveryCueProducesBoundedOriginalWaveform() {
        for cue in SoundCue.allCases {
            let samples = SoundDesign.samples(for: cue, sampleRate: 8_000)
            XCTAssertGreaterThan(samples.count, 400)
            XCTAssertTrue(samples.allSatisfy { $0.isFinite && abs($0) <= 1 })
            XCTAssertTrue(samples.contains { abs($0) > 0.01 })
            XCTAssertEqual(samples.first, 0)
        }
    }

    func testDeterministicDistinctWeaponCuesAndInvalidInput() {
        let pulse = SoundDesign.samples(for: .pulse, sampleRate: 8_000)
        XCTAssertEqual(pulse, SoundDesign.samples(for: .pulse, sampleRate: 8_000))
        XCTAssertNotEqual(pulse, SoundDesign.samples(for: .flux, sampleRate: 8_000))
        XCTAssertEqual(SoundCue.weapon(.nova), .nova)
        XCTAssertTrue(SoundDesign.samples(for: .hit, sampleRate: 0).isEmpty)
    }
}
