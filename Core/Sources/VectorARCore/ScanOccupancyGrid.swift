/// Unknown cells have never been observed. A missing depth return provides no free-space evidence.
public enum OccupancyState: Sendable, Equatable {
    case unknown
    case free
    case occupied
}

public struct ScanCoverage: Sendable, Equatable {
    public let freeCells: Int
    public let occupiedCells: Int
    public let totalCells: Int
    public let resolution: Float

    public var observedFraction: Double {
        Double(freeCells + occupiedCells) / Double(totalCells)
    }

    public var freeVolumeCubicMeters: Double {
        let edge = Double(resolution)
        return Double(freeCells) * edge * edge * edge
    }
}

struct VoxelIndex: Hashable, Sendable {
    var x: Int
    var y: Int
    var z: Int

    subscript(axis: Int) -> Int {
        get {
            switch axis {
            case 0: x
            case 1: y
            default: z
            }
        }
        set {
            switch axis {
            case 0: x = newValue
            case 1: y = newValue
            default: z = newValue
            }
        }
    }
}

/// A bounded, sparse voxel grid in AR world coordinates (meters).
/// Free cells require a valid LiDAR depth ray; occupied observations remain conservative until a new scan.
public struct ScanOccupancyGrid: Sendable {
    public let resolution: Float
    private let halfCells: SIMD3<Int>
    private var cells: [VoxelIndex: OccupancyState] = [:]
    private var freeCount = 0
    private var occupiedCount = 0

    public init(resolution: Float = 0.15, halfExtent: SIMD3<Float> = SIMD3(5, 3, 5)) {
        precondition(resolution.isFinite && resolution > 0)
        precondition((0..<3).allSatisfy {
            halfExtent[$0].isFinite && halfExtent[$0] > 0 && halfExtent[$0] / resolution <= 1_000
        })
        self.resolution = resolution
        halfCells = SIMD3(
            Int((halfExtent.x / resolution).rounded(.up)),
            Int((halfExtent.y / resolution).rounded(.up)),
            Int((halfExtent.z / resolution).rounded(.up))
        )
    }

    public var summary: ScanCoverage {
        ScanCoverage(
            freeCells: freeCount,
            occupiedCells: occupiedCount,
            totalCells: (2 * halfCells.x) * (2 * halfCells.y) * (2 * halfCells.z),
            resolution: resolution
        )
    }

    public func state(at point: SIMD3<Float>) -> OccupancyState {
        guard let index = index(at: point) else { return .unknown }
        return state(at: index)
    }

    func state(at index: VoxelIndex) -> OccupancyState { cells[index] ?? .unknown }

    func center(of index: VoxelIndex) -> SIMD3<Float> {
        (SIMD3(Float(index.x), Float(index.y), Float(index.z)) + SIMD3(repeating: 0.5)) * resolution
    }

    /// Certifies the entire swept volume, including a stationary sphere. Each
    /// subsegment is bounded by an AABB expanded by the radius. The subdivision
    /// limits excess volume on diagonals; it never leaves gaps between samples.
    public func isFreeSweep(from: SIMD3<Float>, to: SIMD3<Float>, radius: Float) -> Bool {
        guard isFinite(from), isFinite(to), radius.isFinite, radius >= 0 else { return false }
        let start = SIMD3<Double>(from) / Double(resolution)
        let end = SIMD3<Double>(to) / Double(resolution)
        let r = Double(radius) / Double(resolution)
        for axis in 0..<3 {
            let limit = Double(halfCells[axis])
            guard min(start[axis], end[axis]) - r >= -limit,
                  max(start[axis], end[axis]) + r < limit else { return false }
        }
        let delta = end - start
        let length = max(abs(delta.x), max(abs(delta.y), abs(delta.z)))
        let steps = max(1, Int(length.rounded(.up)))
        var a = start
        for i in 1...steps {
            let b = i == steps ? end : start + delta * (Double(i) / Double(steps))
            var low = SIMD3<Int>(repeating: 0)
            var high = SIMD3<Int>(repeating: 0)
            for axis in 0..<3 {
                let lower = min(a[axis], b[axis]) - r
                let upper = max(a[axis], b[axis]) + r
                // A finite-radius collider touching a voxel face counts as contact.
                low[axis] = Int((r > 0 ? lower.nextDown : lower).rounded(.down))
                high[axis] = Int(upper.rounded(.down))
            }
            for x in low.x...high.x {
                for y in low.y...high.y {
                    for z in low.z...high.z {
                        let cell = VoxelIndex(x: x, y: y, z: z)
                        if cells[cell] == .free { continue }
                        // The expanded segment box overestimates the sphere near
                        // its corners. Skip cells proven farther than the radius.
                        var distanceSquared = 0.0
                        for axis in 0..<3 {
                            let minimum = Double(cell[axis])
                            let gap = max(0, max(minimum - max(a[axis], b[axis]),
                                                 min(a[axis], b[axis]) - (minimum + 1)))
                            distanceSquared += gap * gap
                        }
                        if distanceSquared <= r * r + 1e-12 { return false }
                    }
                }
            }
            a = b
        }
        return true
    }

    public mutating func markOccupied(at point: SIMD3<Float>) {
        guard let index = index(at: point) else { return }
        markOccupied(index)
    }

    /// Marks cells along the measured segment; the surface cell is occupied.
    /// Stops marking free space when the ray reaches previously observed occupied material.
    public mutating func observe(camera: SIMD3<Float>, surface: SIMD3<Float>) {
        guard isFinite(camera), isFinite(surface), camera != surface else { return }
        let surfaceIndex = index(at: surface)
        let direction = surface - camera
        guard isFinite(direction), let interval = clippedInterval(origin: camera, direction: direction) else {
            return
        }

        // Move clipped endpoints slightly toward the interior to handle the exclusive upper boundary.
        let span = interval.upperBound - interval.lowerBound
        guard span > 0 else {
            if let surfaceIndex { markOccupied(surfaceIndex) }
            return
        }
        let inset = min(span * 0.25, 0.00001)
        let start = camera + direction * (interval.lowerBound + inset)
        let end = camera + direction * (interval.upperBound - inset)
        guard var current = index(at: start), let final = index(at: end) else {
            if let surfaceIndex { markOccupied(surfaceIndex) }
            return
        }

        var step = SIMD3<Int>(repeating: 0)
        var next = SIMD3<Float>(repeating: .infinity)
        var delta = SIMD3<Float>(repeating: .infinity)
        for axis in 0..<3 where direction[axis] != 0 {
            step[axis] = direction[axis] > 0 ? 1 : -1
            let boundaryIndex = current[axis] + (step[axis] > 0 ? 1 : 0)
            let boundary = Float(boundaryIndex) * resolution
            next[axis] = (boundary - camera[axis]) / direction[axis]
            delta[axis] = resolution / abs(direction[axis])
        }

        let maximumSteps = 2 * (halfCells.x + halfCells.y + halfCells.z) + 3
        for _ in 0..<maximumSteps {
            guard contains(current) else { break }
            if current == surfaceIndex || cells[current] == .occupied { break }
            if cells[current] == nil {
                cells[current] = .free
                freeCount += 1
            }
            if current == final { break }

            let boundary = min(next.x, min(next.y, next.z))
            // Advance all tied axes at an edge/corner rather than freeing cells only touched at one point.
            for axis in 0..<3 where abs(next[axis] - boundary) <= 0.000001 {
                current[axis] += step[axis]
                next[axis] += delta[axis]
            }
        }

        if let surfaceIndex { markOccupied(surfaceIndex) }
    }

    public mutating func reset() {
        cells.removeAll(keepingCapacity: true)
        freeCount = 0
        occupiedCount = 0
    }

    private mutating func markOccupied(_ index: VoxelIndex) {
        if cells[index] == .occupied { return }
        if cells[index] == .free { freeCount -= 1 }
        cells[index] = .occupied
        occupiedCount += 1
    }

    private func isFinite(_ point: SIMD3<Float>) -> Bool {
        point.x.isFinite && point.y.isFinite && point.z.isFinite
    }

    private func contains(_ index: VoxelIndex) -> Bool {
        (-halfCells.x..<halfCells.x).contains(index.x)
            && (-halfCells.y..<halfCells.y).contains(index.y)
            && (-halfCells.z..<halfCells.z).contains(index.z)
    }

    func index(at point: SIMD3<Float>) -> VoxelIndex? {
        guard isFinite(point) else { return nil }
        let scaled = point / resolution
        guard (0..<3).allSatisfy({
            scaled[$0] >= -Float(halfCells[$0]) && scaled[$0] < Float(halfCells[$0])
        }) else { return nil }
        return VoxelIndex(
            x: Int(scaled.x.rounded(.down)),
            y: Int(scaled.y.rounded(.down)),
            z: Int(scaled.z.rounded(.down))
        )
    }

    private func clippedInterval(origin: SIMD3<Float>, direction: SIMD3<Float>) -> ClosedRange<Float>? {
        var lower: Float = 0
        var upper: Float = 1
        for axis in 0..<3 {
            let extent = Float(halfCells[axis]) * resolution
            if direction[axis] == 0 {
                guard origin[axis] >= -extent && origin[axis] < extent else { return nil }
                continue
            }
            let near = (-extent - origin[axis]) / direction[axis]
            let far = (extent - origin[axis]) / direction[axis]
            lower = max(lower, min(near, far))
            upper = min(upper, max(near, far))
            guard lower <= upper else { return nil }
        }
        return lower...upper
    }
}
