import Foundation

/// Bounded timing samples and event counts for a gameplay session.
public struct GameplayMetrics: Encodable, Sendable {
    public struct Timing: Encodable, Sendable {
        public let p50: Double?
        public let p95: Double?
    }

    public private(set) var counters: [String: Int] = [:]
    private var simulationSamples: [Double] = []
    private var renderingSamples: [Double] = []
    private static let sampleLimit = 1024

    public init() {}

    public mutating func record(_ cause: String) {
        counters[cause, default: 0] += 1
    }

    public mutating func recordSimulation(milliseconds: Double) {
        Self.append(milliseconds, to: &simulationSamples)
    }

    public mutating func recordRendering(milliseconds: Double) {
        Self.append(milliseconds, to: &renderingSamples)
    }

    public var simulation: Timing { timing(simulationSamples) }
    public var rendering: Timing { timing(renderingSamples) }

    private static func append(_ value: Double, to samples: inout [Double]) {
        guard value.isFinite, value >= 0 else { return }
        if samples.count == sampleLimit { samples.removeFirst() }
        samples.append(value)
    }

    private func timing(_ samples: [Double]) -> Timing {
        let sorted = samples.sorted()
        func percentile(_ fraction: Double) -> Double? {
            guard !sorted.isEmpty else { return nil }
            return sorted[Int(ceil(Double(sorted.count) * fraction)) - 1]
        }
        return Timing(p50: percentile(0.50), p95: percentile(0.95))
    }

    private enum CodingKeys: String, CodingKey { case counters, simulation, rendering }
    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(counters, forKey: .counters)
        try container.encode(simulation, forKey: .simulation)
        try container.encode(rendering, forKey: .rendering)
    }
}

