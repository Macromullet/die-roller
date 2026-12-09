import Testing
import simd

struct ArtisanDiceMeshTests {
    @Test func meshHasFiniteUnitNormalsAndValidOutwardTriangles() {
        let mesh = ArtisanDiceMesh.geometry()
        #expect(mesh.positions.count == mesh.normals.count)
        #expect(mesh.indices.count == mesh.materials.count * 3)
        #expect(mesh.indices.allSatisfy { Int($0) < mesh.positions.count })
        #expect(mesh.materials.allSatisfy { $0 <= 1 })
        #expect(mesh.positions.allSatisfy {
            $0.x.isFinite && $0.y.isFinite && $0.z.isFinite &&
            simd_reduce_max(abs($0)) <= CubeSettlement.side / 2 + 0.00001
        })
        #expect(mesh.normals.allSatisfy { abs(simd_length($0) - 1) < 0.0001 })
        var badTriangles = 0
        for index in stride(from: 0, to: mesh.indices.count, by: 3) {
            let a = Int(mesh.indices[index])
            let b = Int(mesh.indices[index + 1])
            let c = Int(mesh.indices[index + 2])
            let crossProduct = cross(mesh.positions[b] - mesh.positions[a], mesh.positions[c] - mesh.positions[a])
            if simd_length(crossProduct) < 1e-10 || dot(crossProduct, mesh.normals[a]) <= 0 {
                badTriangles += 1
            }
        }
        #expect(badTriangles == 0)
    }

    @Test func everyCatalogFaceHasCorrectCountOfRecessedPips() {
        let mesh = ArtisanDiceMesh.geometry()
        let verticesPerTile = 1 + 9 * 48
        let verticesPerFace = 9 * verticesPerTile
        for (faceIndex, face) in DieCatalog.faces(for: .d6).enumerated() {
            guard case .number(let expected) = face.outcome else { continue }
            let normal = SIMD3<Float>(face.normal)
            var recesses = 0
            for tile in 0..<9 {
                let center = mesh.positions[faceIndex * verticesPerFace + tile * verticesPerTile]
                let depth = CubeSettlement.side / 2 - dot(center, normal)
                if depth > 0.003 {
                    recesses += 1
                    #expect(abs(depth - 0.0032 * (CubeSettlement.side / 0.12)) < 0.00001)
                } else {
                    #expect(abs(depth) < 0.00001)
                }
            }
            #expect(recesses == expected)
        }
    }
}
