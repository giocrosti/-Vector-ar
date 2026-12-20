import RealityKit
import simd
import VectorARCore

@MainActor
protocol WorldQueries: AnyObject {
    func raycast(origin: SIMD3<Float>, direction: SIMD3<Float>, length: Float) -> Float?
    func blocked(from: SIMD3<Float>, to: SIMD3<Float>, radius: Float) -> Bool
    func floorHeight(below point: SIMD3<Float>) -> Float?
}

extension WorldQueries {
    func overlaps(_ point: SIMD3<Float>, radius: Float) -> Bool {
        blocked(from: point, to: point + SIMD3(0, 0.001, 0), radius: radius)
    }

    func floorHeight(below point: SIMD3<Float>) -> Float? {
        raycast(origin: point, direction: [0, -1, 0], length: 5).map { point.y - $0 }
    }

    func clear(_ start: SIMD3<Float>, _ end: SIMD3<Float>) -> Bool {
        let delta = end - start
        let distance = simd_length(delta)
        return distance < 0.001 || raycast(origin: start, direction: delta / distance, length: distance) == nil
    }
}

@MainActor
final class ARWorldQueries: WorldQueries {
    private let scene: RealityKit.Scene
    private var spheres: [Float: ShapeResource] = [:]
    private let identity = simd_quatf(angle: 0, axis: [0, 1, 0])

    init(view: ARView) { scene = view.scene }

    func raycast(origin: SIMD3<Float>, direction: SIMD3<Float>, length: Float) -> Float? {
        scene.raycast(origin: origin, direction: direction, length: length,
                      query: .nearest, mask: .sceneUnderstanding, relativeTo: nil).first?.distance
    }

    func blocked(from: SIMD3<Float>, to: SIMD3<Float>, radius: Float) -> Bool {
        let sphere = spheres[radius] ?? ShapeResource.generateSphere(radius: radius)
        spheres[radius] = sphere
        return !scene.convexCast(convexShape: sphere, fromPosition: from, fromOrientation: identity,
                                 toPosition: to, toOrientation: identity, query: .any,
                                 mask: .sceneUnderstanding, relativeTo: nil).isEmpty
    }
}
