import RealityKit
import simd

/// Six continuous rounded surfaces, tiled around pip centers.
/// Pips are concave geometry cut into the surface, not decals or raised spheres.
nonisolated enum ArtisanDiceMesh {
    struct Geometry {
        let positions: [SIMD3<Float>]
        let normals: [SIMD3<Float>]
        let indices: [UInt32]
        let materials: [UInt32]
    }

    static func geometry(kind: DieKind = .d6) -> Geometry {
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var indices: [UInt32] = []
        var materials: [UInt32] = []
        let sectors = 48
        let rings: [Float] = [0.002, 0.004, 0.006, 0.008, 0.009, 0.010, 0.012, 0.014]
        // Author the detailed surface at its original size, then scale every
        // position uniformly so bevels, pip spacing, and recess depths grow together.
        let half: Float = 0.06
        let radius: Float = 0.011
        let inner = half - radius

        for (faceIndex, face) in DieCatalog.faces(for: .d6).enumerated() {
            guard case .number(let value) = face.outcome else { continue }
            let rotation = simd_quatf(from: [0, 0, 1], to: SIMD3<Float>(face.normal))
            for row in -1...1 {
                for column in -1...1 {
                    let pip = kind != .color && hasPip(value, column: column, row: row)
                    let center = SIMD2<Float>(Float(column), Float(row)) * 0.032
                    func surface(_ uv: SIMD2<Float>) -> SIMD3<Float> {
                        let raw = SIMD3<Float>(uv.x, uv.y, half)
                        let core = simd_clamp(raw, SIMD3(repeating: -inner), SIMD3(repeating: inner))
                        var point = core + normalize(raw - core) * radius
                        let distance = simd_length(uv - center)
                        if pip && distance < 0.010 {
                            // A smooth bowl with a level tangent at its rim.
                            let t = distance / 0.010
                            point.z -= 0.0032 * pow(1 - t * t, 2)
                        }
                        return point
                    }
                    func appendVertex(_ uv: SIMD2<Float>) {
                        let epsilon: Float = 0.00002
                        let du = surface(uv + [epsilon, 0]) - surface(uv - [epsilon, 0])
                        let dv = surface(uv + [0, epsilon]) - surface(uv - [0, epsilon])
                        positions.append(rotation.act(surface(uv)) * (CubeSettlement.side / 0.12))
                        normals.append(rotation.act(normalize(cross(du, dv))))
                    }
                    let start = UInt32(positions.count)
                    appendVertex(center)
                    for ring in 0...rings.count {
                        for sector in 0..<sectors {
                            let angle = Float(sector) * 2 * .pi / Float(sectors)
                            let direction = SIMD2<Float>(cos(angle), sin(angle))
                            let low = SIMD2<Float>(column == -1 ? -half : (column == 0 ? -0.016 : 0.016),
                                                   row == -1 ? -half : (row == 0 ? -0.016 : 0.016))
                            let high = SIMD2<Float>(column == 1 ? half : (column == 0 ? 0.016 : -0.016),
                                                    row == 1 ? half : (row == 0 ? 0.016 : -0.016))
                            let edge = SIMD2<Float>(direction.x >= 0 ? high.x - center.x : center.x - low.x,
                                                    direction.y >= 0 ? high.y - center.y : center.y - low.y)
                            let boundary = min(edge.x / max(abs(direction.x), 0.00001),
                                               edge.y / max(abs(direction.y), 0.00001))
                            let distance = ring < rings.count ? rings[ring] : boundary
                            appendVertex(center + direction * distance)
                        }
                    }
                    for sector in 0..<sectors {
                        let next = (sector + 1) % sectors
                        indices += [start, start + 1 + UInt32(sector), start + 1 + UInt32(next)]
                        materials.append(kind == .color ? UInt32(faceIndex) : (pip ? 1 : 0))
                    }
                    for ring in 1...rings.count {
                        for sector in 0..<sectors {
                            let next = (sector + 1) % sectors
                            let a = start + 1 + UInt32((ring - 1) * sectors + sector)
                            let b = start + 1 + UInt32(ring * sectors + sector)
                            let c = start + 1 + UInt32(ring * sectors + next)
                            let d = start + 1 + UInt32((ring - 1) * sectors + next)
                            indices += [a, b, c, a, c, d]
                            let dark = pip && ring <= 4
                            let material: UInt32 = kind == .color ? UInt32(faceIndex) : (dark ? 1 : 0)
                            materials += [material, material]
                        }
                    }
                }
            }
        }
        return Geometry(positions: positions, normals: normals, indices: indices, materials: materials)
    }

    @MainActor static func make(kind: DieKind = .d6) throws -> MeshResource {
        let geometry = geometry(kind: kind)
        var descriptor = MeshDescriptor(name: "Rounded ivory D6 with recessed pips")
        descriptor.positions = MeshBuffers.Positions(geometry.positions)
        descriptor.normals = MeshBuffers.Normals(geometry.normals)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(
            zip(geometry.positions, geometry.normals).map { position, normal in
                let axes: SIMD2<Float>
                if abs(normal.y) >= max(abs(normal.x), abs(normal.z)) {
                    axes = [position.x, position.z]
                } else if abs(normal.x) >= abs(normal.z) {
                    axes = [position.z, position.y]
                } else {
                    axes = [position.x, position.y]
                }
                return axes / CubeSettlement.side + SIMD2<Float>(repeating: 0.5)
            })
        descriptor.primitives = .triangles(geometry.indices)
        descriptor.materials = .perFace(geometry.materials)
        return try MeshResource.generate(from: [descriptor])
    }

    private static func hasPip(_ value: Int, column: Int, row: Int) -> Bool {
        if column == 0 && row == 0 { return value % 2 == 1 }
        if abs(column) == 1 && row == column { return value >= 2 }
        if abs(column) == 1 && row == -column { return value >= 4 }
        return value == 6 && abs(column) == 1 && row == 0
    }
}
