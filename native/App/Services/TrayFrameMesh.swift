import RealityKit
import simd

/// One closed sweep around the tray, with no overlapping wall end caps.
@MainActor
enum TrayFrameMesh {
    static func make(outer: Float = 0.68, inner: Float = 0.6,
                     bottom: Float = -0.075, top: Float = 0.22,
                     bevel: Float = 0.008, textureScale: SIMD2<Float> = .init(repeating: 1)) throws -> MeshResource {
        // Cross-section travels up the outside, across the rim, down the inside.
        let profile: [(extent: Float, y: Float, outward: Float, upward: Float)] = [
            (outer, bottom, 1, 0), (outer, top - bevel, 1, 0),
            (outer - bevel, top, 0, 1), (inner + bevel, top, 0, 1),
            (inner, top - bevel, -1, 0), (inner, bottom, -1, 0)
        ]
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uv: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        let steps = 16
        let perimeterCount = 4 * (steps + 1)
        for (section, point) in profile.enumerated() {
            for index in 0...perimeterCount {
                let wrapped = index % perimeterCount
                let corner = wrapped / (steps + 1)
                let step = wrapped % (steps + 1)
                let angle = Float(corner) * .pi / 2 + Float(step) / Float(steps) * .pi / 2
                let direction = SIMD2<Float>(cos(angle), sin(angle))
                let signs: [SIMD2<Float>] = [[1, 1], [-1, 1], [-1, -1], [1, -1]]
                let radius: Float = 0.012 + (point.extent - inner)
                let center = signs[corner] * (point.extent - radius)
                let p = center + direction * radius
                positions.append([p.x, point.y, p.y])
                normals.append([direction.x * point.outward, point.upward, direction.y * point.outward])
                uv.append([Float(index) / Float(perimeterCount), Float(section) / Float(profile.count)])
            }
        }
        let stride = perimeterCount + 1
        // Measure the scaled surface rather than vertex indices: long straight
        // rails need more grain than the densely tessellated rounded corners.
        // Whole repeats close the texture seam at the end of each ring.
        for section in 0..<profile.count {
            let offset = section * stride
            var distances = [Float](repeating: 0, count: stride)
            for index in 1..<stride {
                let delta = positions[offset + index] - positions[offset + index - 1]
                distances[index] = distances[index - 1] + simd_length(
                    SIMD2<Float>(delta.x * textureScale.x, delta.z * textureScale.y))
            }
            let perimeter = max(distances[perimeterCount], 0.001)
            let repeats = max(1, (perimeter / 1.36).rounded())
            for index in 0..<stride {
                var across: Float = 0
                for row in 1...max(section, 1) where row <= section {
                    let delta = positions[row * stride + index] - positions[(row - 1) * stride + index]
                    across += simd_length(delta * SIMD3<Float>(textureScale.x, 1, textureScale.y))
                }
                uv[offset + index] = [distances[index] / perimeter * repeats, across / 0.6]
            }
        }
        for section in 0..<profile.count {
            let nextSection = (section + 1) % profile.count
            for index in 0..<perimeterCount {
                let a = UInt32(section * stride + index)
                let b = UInt32(section * stride + index + 1)
                let c = UInt32(nextSection * stride + index + 1)
                let d = UInt32(nextSection * stride + index)
                indices += [a, d, c, a, c, b]
            }
        }
        var mesh = MeshDescriptor(name: "Continuous tray frame")
        mesh.positions = MeshBuffers.Positions(positions)
        mesh.normals = MeshBuffers.Normals(normals)
        mesh.textureCoordinates = MeshBuffers.TextureCoordinates(uv)
        mesh.primitives = .triangles(indices)
        return try MeshResource.generate(from: [mesh])
    }
}
