import RealityKit
import CoreGraphics
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// Small deterministic procedural textures, generated once per scene.
@MainActor
enum TrayMaterials {
    static func wood() throws -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        let texture = try texture(normal: false, felt: false)
        material.baseColor = .init(texture: .init(texture))
        material.roughness = 0.3
        material.clearcoat = 0.9
        material.clearcoatRoughness = 0.16
        return material
    }

    static func felt() throws -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(texture: .init(try texture(normal: false, felt: true)))
        material.normal = .init(texture: .init(try texture(normal: true, felt: true)))
        material.roughness = 0.97
        return material
    }

    static func ivory() -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: .init(red: 0.94, green: 0.89, blue: 0.76, alpha: 1))
        material.roughness = 0.23
        material.clearcoat = 0.65
        material.clearcoatRoughness = 0.2
        return material
    }

    static func ink() -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: .init(red: 0.018, green: 0.023, blue: 0.020, alpha: 1))
        material.roughness = 0.32
        return material
    }

    static func brass() -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: .init(red: 0.58, green: 0.38, blue: 0.13, alpha: 1))
        material.metallic = 0.8
        material.roughness = 0.3
        return material
    }

    private static func texture(normal: Bool, felt: Bool) throws -> TextureResource {
        let size = 256
        var bytes = [UInt8](repeating: 255, count: size * size * 4)
        for y in 0..<size {
            for x in 0..<size {
                let u = Float(x) / Float(size)
                let v = Float(y) / Float(size)
                let noise = Float((x &* 374761393 ^ y &* 668265263) & 1023) / 1023
                let color: SIMD3<Float>
                if normal {
                    color = [0.5 + (noise - 0.5) * 0.18,
                             0.5 + (Float((x &* 127 ^ y &* 983) & 255) / 255 - 0.5) * 0.12, 1]
                } else if felt {
                    let fiber = 0.88 + 0.2 * noise + 0.025 * sin(Float(x * y) * 2.3)
                    color = SIMD3<Float>(0.045, 0.26, 0.17) * fiber
                } else {
                    // Fibers run along the rail (u), with gentle variation across
                    // its width (v). Low contrast avoids stripes and moiré at a distance.
                    let bend = 0.006 * sin(u * 2 * .pi) + 0.003 * sin(u * 6 * .pi)
                    let grain = sin((v + bend) * 28 * .pi)
                    let fine = sin((v + bend) * 94 * .pi)
                    let tone = 0.92 + grain * 0.045 + fine * 0.012 + noise * 0.02
                    color = SIMD3<Float>(0.38, 0.19, 0.085) * tone
                }
                let offset = (y * size + x) * 4
                for channel in 0..<3 {
                    bytes[offset + channel] = UInt8(max(0, min(255, color[channel] * 255)))
                }
            }
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: size, height: size, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true,
                                  intent: .defaultIntent) else { throw MaterialError.imageCreation }
        return try TextureResource(image: image, options: .init(semantic: normal ? .normal : .color))
    }

    static func studioEnvironment() async throws -> EnvironmentResource {
        let width = 512
        let height = 256
        var bytes = [UInt8](repeating: 255, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let u = Float(x) / Float(width)
                let v = Float(y) / Float(height)
                // Broad photographic softboxes in a subdued room. Reflections only;
                // the view background stays the app's dark table color.
                let warmBox = exp(-pow((u - 0.23) / 0.09, 8) - pow((v - 0.3) / 0.16, 8))
                let coolBox = exp(-pow((u - 0.72) / 0.055, 8) - pow((v - 0.35) / 0.20, 8))
                let color = SIMD3<Float>(repeating: 0.16)
                    + SIMD3<Float>(0.82, 0.73, 0.60) * warmBox
                    + SIMD3<Float>(0.52, 0.64, 0.80) * coolBox
                let offset = (y * width + x) * 4
                for channel in 0..<3 {
                    bytes[offset + channel] = UInt8(max(0, min(255, color[channel] * 255)))
                }
            }
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true,
                                  intent: .defaultIntent) else { throw MaterialError.imageCreation }
        return try await EnvironmentResource(equirectangular: image, options: .init())
    }

    private enum MaterialError: Error { case imageCreation }
}
