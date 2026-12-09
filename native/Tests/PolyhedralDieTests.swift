import Testing
import simd

struct PolyhedralDieTests {
    @Test func releaseSelectionExcludesD20ButPreservesItsModel() {
        #expect(DieKind.availableCases == [.d6, .color, .d8, .d10, .d12])
        #expect(DieKind.allCases.contains(.d20))
        #expect(!DieKind.d20.isAvailable)
    }

    @Test(arguments: [DieKind.d8, .d10, .d12, .d20])
    func hullAndLabelsMatchReference(kind: DieKind) throws {
        let shape = try #require(DieShapeCatalog.shape(for: kind))
        #expect(shape.faces.count == kind.sides)
        #expect(Set(shape.faces.map(\.value)) == Set(1...kind.sides))
        for (face, reference) in zip(shape.faces, DieCatalog.faces(for: kind)) {
            #expect(simd_distance(face.normal, SIMD3<Float>(reference.normal)) < 0.00001)
            #expect(reference.outcome == .number(face.value))
        }
        for surface in shape.surfaces {
            #expect(surface.vertices.count >= 3)
            #expect(abs(simd_length(surface.normal) - 1) < 0.00001)
            let plane = dot(surface.normal, surface.vertices[0])
            #expect(shape.surfaces.flatMap(\.vertices).allSatisfy { dot(surface.normal, $0) <= plane + 0.00001 })
            for index in 1..<(surface.vertices.count - 1) {
                let area = cross(surface.vertices[index] - surface.vertices[0],
                                 surface.vertices[index + 1] - surface.vertices[0])
                #expect(dot(area, surface.normal) > 0)
            }
        }
    }

    @Test(arguments: DieKind.allCases)
    func everyFaceCanSettleWithItsVisibleOutcome(kind: DieKind) {
        for face in DieCatalog.faces(for: kind) {
            let orientation = simd_quatf(from: SIMD3<Float>(face.normal), to: [0, 1, 0])
            let height = CubeSettlement.restingHeight(kind: kind, orientation: orientation)
            let pose = CubeSettlement.Snapshot(position: [0, height, 0], orientation: orientation.vector,
                                                linearVelocity: .zero, angularVelocity: .zero)
            #expect(CubeSettlement.outcome(for: pose, kind: kind) == face.outcome)
            var tracker = CubeSettlement.Tracker()
            var outcomes: [DieOutcome]?
            for _ in 0..<7 { outcomes = tracker.update([pose], elapsed: 0.1, kind: kind) }
            #expect(outcomes == [face.outcome])
            let airborne = CubeSettlement.Snapshot(position: [0, height + 0.02, 0], orientation: orientation.vector,
                                                   linearVelocity: .zero, angularVelocity: .zero)
            #expect(CubeSettlement.outcome(for: airborne, kind: kind) == nil)
        }
    }

    @Test(arguments: [DieKind.d8, .d10, .d12, .d20])
    func collisionHullHasOnlyNumberedSupportFaces(kind: DieKind) throws {
        let shape = try #require(DieShapeCatalog.shape(for: kind))
        let vertices = shape.collisionVertices
        // Every supporting plane determined by three hull vertices must match
        // a numbered face. This catches accidental extra bevel landing surfaces.
        for i in 0..<(vertices.count - 2) {
            for j in (i + 1)..<(vertices.count - 1) {
                for k in (j + 1)..<vertices.count {
                    let area = cross(vertices[j] - vertices[i], vertices[k] - vertices[i])
                    guard simd_length(area) > 0.000001 else { continue }
                    var normal = normalize(area)
                    if dot(normal, vertices[i]) < 0 { normal = -normal }
                    let height = dot(normal, vertices[i])
                    guard vertices.allSatisfy({ dot(normal, $0) <= height + 0.00001 }) else { continue }
                    #expect(shape.faces.contains { dot($0.normal, normal) > 0.99999 })
                }
            }
        }
    }

    @Test func observedTiltedD20PoseStillCannotScore() {
        // Captured from the simulator: an isolated D20 sleeping on its bevel.
        let pose = CubeSettlement.Snapshot(position: [-0.45203087, 0.10828489, 0.3325096],
            orientation: [0.49987033, 0.1009592, -0.36609653, 0.7784023],
            linearVelocity: .zero, angularVelocity: .zero)
        #expect(CubeSettlement.outcome(for: pose, kind: .d20) == nil)
    }

    @Test func colorCubeHasSixSolidFaceMaterialsWithoutPips() {
        let mesh = ArtisanDiceMesh.geometry(kind: .color)
        #expect(Set(mesh.materials) == Set((0..<6).map(UInt32.init)))
        let verticesPerFace = 9 * (1 + 9 * 48)
        for (index, face) in DieCatalog.faces(for: .color).enumerated() {
            let normal = SIMD3<Float>(face.normal)
            for tile in 0..<9 {
                let center = mesh.positions[index * verticesPerFace + tile * (1 + 9 * 48)]
                #expect(abs(dot(center, normal) - CubeSettlement.side / 2) < 0.00001)
            }
        }
    }
}
