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
    static func dice(_ preset: DiceMaterial) throws -> PhysicallyBasedMaterial {
        switch preset {
        case .gummy:
            var material = PhysicallyBasedMaterial()
            material.baseColor = .init(tint: .init(red: 0.95, green: 0.12, blue: 0.3, alpha: 1))
            material.roughness = 0.16
            material.clearcoat = 1.0
            material.clearcoatRoughness = 0.08
            material.blending = .transparent(opacity: .init(floatLiteral: 0.64))
            material.subsurfaceWeight = .init(scale: 0.35)
            material.subsurfaceColor = .init(color: CGColor(red: 1, green: 0.2, blue: 0.35, alpha: 1))
            return material
        case .ivory:
            return ivory()
        case .wood:
            var material = try wood()
            material.roughness = 0.42
            material.clearcoat = 0.3
            return material
        case .steel:
            var material = PhysicallyBasedMaterial()
            material.baseColor = .init(tint: .init(white: 0.72, alpha: 1))
            material.metallic = 1.0
            material.roughness = 0.24
            return material
        case .rubber:
            var material = PhysicallyBasedMaterial()
            material.baseColor = .init(tint: .init(red: 0.16, green: 0.25, blue: 0.29, alpha: 1))
            material.roughness = 0.92
            material.normal = .init(texture: .init(try texture(normal: true, felt: true)))
            return material
        }
    }

    static func markings(for preset: DiceMaterial) -> PhysicallyBasedMaterial {
        guard preset == .rubber || preset == .wood || preset == .steel else { return ink() }
        var material = ivory()
        material.roughness = 0.65
        return material
    }

    static func surface(_ preset: TableSurface) throws -> PhysicallyBasedMaterial {
        switch preset {
        case .felt: return try felt()
        case .wood: return try wood()
        case .steel:
            var material = try dice(.steel)
            material.roughness = 0.36
            return material
        case .glass:
            // Opaque backing under smoked glass: glossy dielectric, not a metal.
            var material = PhysicallyBasedMaterial()
            material.baseColor = .init(tint: .init(red: 0.07, green: 0.12, blue: 0.14, alpha: 1))
            material.roughness = 0.06
            material.clearcoat = 1.0
            material.clearcoatRoughness = 0.04
            return material
        }
    }

    static func themed(_ theme: TrayTheme, rail: Bool) throws -> PhysicallyBasedMaterial {
        if theme == .classic { return rail ? try wood() : try felt() }
        var material = rail ? ivory() : try felt()
        material.baseColor = .init(texture: .init(try themeTexture(theme, rail: rail)))
        if rail {
            material.roughness = 0.25
            material.clearcoat = 0.8
        }
        return material
    }

    private static func themeTexture(_ theme: TrayTheme, rail: Bool) throws -> TextureResource {
        let size = 512
        guard let context = CGContext(data: nil, width: size, height: size,
            bitsPerComponent: 8, bytesPerRow: size * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw MaterialError.imageCreation }

        func fill(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) {
            context.setFillColor(CGColor(red: r, green: g, blue: b, alpha: a))
        }
        if theme == .cloudCastle {
            fill(rail ? 0.57 : 0.28, rail ? 0.38 : 0.57, rail ? 0.79 : 0.78)
        } else {
            fill(rail ? 0.93 : 0.75, rail ? 0.43 : 0.87, rail ? 0.61 : 0.83)
        }
        context.fill(CGRect(x: 0, y: 0, width: size, height: size))
        if rail {
            // Broad bands remain readable on the narrow rounded frame.
            for index in -2...9 {
                context.saveGState()
                context.translateBy(x: CGFloat(index * 80), y: 0)
                context.rotate(by: -.pi / 8)
                fill(1, 0.91, 0.81, theme == .candyShop ? 0.85 : 0.22)
                context.fill(CGRect(x: 0, y: -100, width: 34, height: 750))
                context.restoreGState()
            }
        } else if theme == .cloudCastle {
            for index in 0..<7 {
                let x = CGFloat((index * 173 + 45) % 440)
                let y = CGFloat((index * 109 + 60) % 440)
                fill(0.94, 0.95, 1, 0.7)
                context.fillEllipse(in: CGRect(x: x, y: y, width: 66, height: 24))
                context.fillEllipse(in: CGRect(x: x + 10, y: y + 5, width: 30, height: 30))
                context.fillEllipse(in: CGRect(x: x + 32, y: y + 3, width: 24, height: 25))
            }
            for index in 0..<22 {
                let x = CGFloat((index * 137 + 22) % 490)
                let y = CGFloat((index * 83 + 35) % 490)
                let star = CGMutablePath()
                for point in 0..<10 {
                    let angle = CGFloat(point) * .pi / 5 - .pi / 2
                    let radius: CGFloat = point.isMultiple(of: 2) ? 7 : 3
                    let position = CGPoint(x: x + cos(angle) * radius, y: y + sin(angle) * radius)
                    if point == 0 { star.move(to: position) } else { star.addLine(to: position) }
                }
                star.closeSubpath()
                fill(1, 0.86, 0.43)
                context.addPath(star)
                context.fillPath()
            }
        } else {
            let colors: [(CGFloat, CGFloat, CGFloat)] = [(0.94, 0.4, 0.57), (0.56, 0.4, 0.8),
                (1, 0.78, 0.32), (0.29, 0.66, 0.81), (1, 0.95, 0.84)]
            for index in 0..<80 {
                let color = colors[index % colors.count]
                context.saveGState()
                context.translateBy(x: CGFloat((index * 137 + 12) % 500), y: CGFloat((index * 97 + 22) % 500))
                context.rotate(by: CGFloat(index) * 1.7)
                fill(color.0, color.1, color.2)
                context.addPath(CGPath(roundedRect: CGRect(x: -2, y: -6, width: 4, height: 12),
                                      cornerWidth: 2, cornerHeight: 2, transform: nil))
                context.fillPath()
                context.restoreGState()
            }
        }
        guard let image = context.makeImage() else { throw MaterialError.imageCreation }
        return try TextureResource(image: image, options: .init(semantic: .color))
    }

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
