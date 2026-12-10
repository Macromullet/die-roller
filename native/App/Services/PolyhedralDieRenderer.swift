import RealityKit
import simd
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Builds reusable native mesh resources. Labels are shallow geometry attached to
/// faces; only the beveled body participates in collision detection.
@MainActor enum PolyhedralDieRenderer {
    static func make(_ geometry: PolyhedralDie) throws -> ModelEntity {
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var textureCoordinates: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        for surface in geometry.surfaces where surface.vertices.count >= 3 {
            let start = UInt32(positions.count)
            positions += surface.vertices
            normals += Array(repeating: surface.normal, count: surface.vertices.count)
            let reference: SIMD3<Float> = abs(surface.normal.y) < 0.9 ? [0, 1, 0] : [1, 0, 0]
            let tangent = simd_normalize(simd_cross(reference, surface.normal))
            let bitangent = simd_cross(surface.normal, tangent)
            textureCoordinates += surface.vertices.map {
                [simd_dot($0, tangent) / CubeSettlement.side + 0.5,
                 simd_dot($0, bitangent) / CubeSettlement.side + 0.5]
            }
            for index in 1..<(surface.vertices.count - 1) {
                indices += [start, start + UInt32(index), start + UInt32(index + 1)]
            }
        }
        var descriptor = MeshDescriptor(name: "Beveled polyhedral die")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.normals = MeshBuffers.Normals(normals)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(textureCoordinates)
        descriptor.primitives = .triangles(indices)
        let die = ModelEntity(mesh: try MeshResource.generate(from: [descriptor]), materials: [TrayMaterials.ivory()])
        for face in geometry.faces {
            // Underlines distinguish 6 and 9 when the die is viewed upside down.
            let label = MeshResource.generateText(String(face.value), extrusionDepth: 0.00015,
                font: .systemFont(ofSize: 1, weight: .semibold))
            let bounds = label.bounds
            let size = bounds.max - bounds.min
            let scale = face.labelRadius * 1.25 / max(size.x, size.y)
            let text = ModelEntity(mesh: label, materials: [TrayMaterials.ink()])
            text.scale = .init(repeating: scale)
            text.position = -(bounds.min + bounds.max) * (scale / 2)
            text.position.z = 0.0002
            let anchor = Entity()
            anchor.orientation = simd_quatf(from: [0, 0, 1], to: face.normal)
            anchor.position = face.center
            anchor.addChild(text)
            if face.value == 6 || face.value == 9 {
                let line = ModelEntity(mesh: .generateBox(size: [face.labelRadius * 0.6, 0.0015, 0.0002]),
                                       materials: [TrayMaterials.ink()])
                line.position = [0, -size.y * scale / 2 - 0.003, 0.0002]
                anchor.addChild(line)
            }
            die.addChild(anchor)
        }
        return die
    }

    static func colorMaterials(base: PhysicallyBasedMaterial? = nil) -> [PhysicallyBasedMaterial] {
        let rgb: [SIMD3<Float>] = [[255, 122, 0], [255, 42, 163], [245, 196, 0],
                                  [0, 87, 255], [0, 179, 65], [204, 0, 0]]
        return rgb.map { color in
            var material = base ?? TrayMaterials.ivory()
            material.baseColor = .init(tint: .init(red: CGFloat(color.x / 255), green: CGFloat(color.y / 255),
                                                   blue: CGFloat(color.z / 255), alpha: 1))
            return material
        }
    }
}
