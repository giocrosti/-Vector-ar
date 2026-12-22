import RealityKit
import simd

/// Temporary depth-only geometry supplements the native scene mesh at the
/// edge of a cover. Cells are independent so they never bridge a depth jump.
@MainActor
final class DroneCoverMask {
    private let patch = ModelEntity()
    private var lastUpdate = -Double.infinity

    func update(depth: DepthCoverFrame?, center: SIMD3<Float>, radius: Float, parent: Entity) {
        guard let depth else {
            patch.isEnabled = false
            lastUpdate = -.infinity
            return
        }
        let p = depth.inverse * SIMD4<Float>(center, 1)
        let lens = depth.lens
        guard -p.z > radius, let uv = lens.pixel([p.x, p.y, p.z]) else {
            patch.isEnabled = false
            return
        }
        // World-locked between updates. The native mesh remains active at all times.
        guard depth.timestamp - lastUpdate >= 1.0 / 15 else { return }
        lastUpdate = depth.timestamp
        let half = Int(ceil(min(Float(max(lens.size.x, lens.size.y)), max(lens.focal.x, lens.focal.y) * radius / (-p.z - radius))))
        let step = max(1, (half + 9) / 10)
        var points = [SIMD3<Float>]()
        var indices = [UInt32]()
        let limit = -p.z - radius
        let xEnd = min(uv.x + half + 1, lens.size.x)
        let yEnd = min(uv.y + half + 1, lens.size.y)
        for y in stride(from: max(uv.y - half, 0), to: yEnd, by: step) {
            for x in stride(from: max(uv.x - half, 0), to: xEnd, by: step) {
                let x1 = min(xEnd, x + step), y1 = min(yEnd, y + step)
                let mx = (x + x1) / 2, my = (y + y1) / 2
                guard let z = depth.read(mx, my), z >= 0.2, z <= 5, z < limit else { continue }
                let axis = (SIMD2(Float(mx) + 0.5, Float(my) + 0.5) - lens.principal) / lens.focal
                let ray = SIMD3<Float>(axis.x, -axis.y, -1)
                guard let median = lens.distance(along: ray, read: depth.read),
                      median < limit * simd_length(ray) else { continue }
                let a = (SIMD2(Float(x), Float(y)) - lens.principal) / lens.focal * z
                let b = (SIMD2(Float(x1), Float(y1)) - lens.principal) / lens.focal * z
                let i = UInt32(points.count)
                points += [[a.x,-a.y,-z], [a.x,-b.y,-z], [b.x,-b.y,-z], [b.x,-a.y,-z]]
                indices += [i,i+1,i+2,i,i+2,i+3]
            }
        }
        guard !indices.isEmpty else { patch.isEnabled = false; return }
        var descriptor = MeshDescriptor(name: "lidarCover")
        descriptor.positions = MeshBuffers.Positions(points)
        descriptor.primitives = .triangles(indices)
        guard let mesh = try? MeshResource.generate(from: [descriptor]) else {
            patch.isEnabled = false
            return
        }
        if patch.parent == nil { parent.addChild(patch) }
        patch.model = ModelComponent(mesh: mesh, materials: [OcclusionMaterial()])
        patch.setTransformMatrix(depth.camera, relativeTo: nil)
        patch.isEnabled = true
    }
}
