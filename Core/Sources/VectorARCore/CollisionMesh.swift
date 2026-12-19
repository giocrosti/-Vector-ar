import Foundation

typealias Point3 = SIMD3<Float>

extension SIMD3 where Scalar == Float {
    var isFinitePoint: Bool { x.isFinite && y.isFinite && z.isFinite }
}

/// Broad phase only. Contact with the boundaries counts as overlap.
struct CollisionBounds: Sendable {
    private var low = Point3(repeating: .infinity)
    private var high = Point3(repeating: -.infinity)

    mutating func include(_ point: Point3) {
        low = Point3(min(low.x, point.x), min(low.y, point.y), min(low.z, point.z))
        high = Point3(max(high.x, point.x), max(high.y, point.y), max(high.z, point.z))
    }

    func overlaps(_ other: Self, padding: Float) -> Bool {
        for axis in 0..<3 {
            if high[axis] + padding < other.low[axis] || low[axis] - padding > other.high[axis] {
                return false
            }
        }
        return true
    }
}

public struct CollisionTriangle: Sendable {
    let a: Point3
    let b: Point3
    let c: Point3
    let bounds: CollisionBounds

    public init(_ a: SIMD3<Float>, _ b: SIMD3<Float>, _ c: SIMD3<Float>) {
        self.a = a
        self.b = b
        self.c = c
        var box = CollisionBounds()
        box.include(a)
        box.include(b)
        box.include(c)
        bounds = box
    }

    var isValid: Bool { a.isFinitePoint && b.isFinitePoint && c.isFinitePoint }
}

/// Keep one mesh per AR anchor. Replacing an anchor rebuilds only its own bounds.
public struct CollisionMesh: Sendable {
    let triangles: [CollisionTriangle]
    let bounds: CollisionBounds
    private(set) var isValid: Bool
    private var solid: Box?

    public init(triangles: [CollisionTriangle]) {
        self.triangles = triangles
        var box = CollisionBounds()
        var valid = true
        for face in triangles {
            valid = valid && face.isValid
            box.include(face.a)
            box.include(face.b)
            box.include(face.c)
        }
        bounds = box
        isValid = valid
    }

    private struct Box: Sendable {
        let center: Point3
        let half: Point3
        let cosine: Float
        let sine: Float

        func vertex(_ x: Float, _ y: Float, _ z: Float) -> Point3 {
            let p = Point3(x, y, z) * half
            return center + Point3(cosine * p.x + sine * p.z, p.y, -sine * p.x + cosine * p.z)
        }

        func contains(_ point: Point3) -> Bool {
            let p = point - center
            return abs(cosine * p.x - sine * p.z) <= half.x
                && abs(p.y) <= half.y && abs(sine * p.x + cosine * p.z) <= half.z
        }
    }

    func contains(_ point: Point3) -> Bool { solid?.contains(point) ?? false }

    /// Full side lengths in meters. Yaw follows the right-handed rotation around +Y.
    public static func box(center: SIMD3<Float>, size: SIMD3<Float>, yaw: Float) -> CollisionMesh {
        guard center.isFinitePoint, size.isFinitePoint, yaw.isFinite,
              size.x > 0, size.y > 0, size.z > 0 else {
            var invalid = Self(triangles: [])
            invalid.isValid = false
            return invalid
        }
        let box = Box(center: center, half: size * 0.5, cosine: cos(yaw), sine: sin(yaw))
        let vertices = [
            box.vertex(-1, -1, -1), box.vertex(1, -1, -1), box.vertex(1, 1, -1), box.vertex(-1, 1, -1),
            box.vertex(-1, -1,  1), box.vertex(1, -1,  1), box.vertex(1, 1,  1), box.vertex(-1, 1,  1)
        ]
        var faces: [CollisionTriangle] = []
        for (a, b, c, d) in [(0,1,2,3), (4,7,6,5), (0,4,5,1), (3,2,6,7), (0,3,7,4), (1,5,6,2)] {
            faces.append(CollisionTriangle(vertices[a], vertices[b], vertices[c]))
            faces.append(CollisionTriangle(vertices[a], vertices[c], vertices[d]))
        }
        var mesh = Self(triangles: faces)
        mesh.solid = box
        return mesh
    }
}
