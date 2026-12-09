import simd

/// Maps a finger segment onto a die's height in the top-down perspective camera.
nonisolated enum FingerPush {
    struct Hit {
        let velocityChange: SIMD3<Float>
        let contactOffset: SIMD3<Float>
    }

    static func hit(from start: SIMD2<Float>, to end: SIMD2<Float>, elapsed: Double,
                    diePosition: SIMD3<Float>, viewport: TrayViewport) -> Hit? {
        guard elapsed.isFinite, elapsed > 0, elapsed < 0.25,
              [start.x, start.y, end.x, end.y, diePosition.x, diePosition.y, diePosition.z].allSatisfy({ $0.isFinite })
        else { return nil }
        let halfHeight = max(0.01, viewport.cameraHeight - diePosition.y) * tan(Float.pi * 21 / 180)
        let halfSize = SIMD2<Float>(halfHeight * viewport.scale.x / viewport.scale.z, halfHeight)
        let a = (start * 2 - 1) * halfSize
        let b = (end * 2 - 1) * halfSize
        let segment = b - a
        let lengthSquared = simd_length_squared(segment)
        guard lengthSquared > 0.000001 else { return nil }
        let center = SIMD2<Float>(diePosition.x, diePosition.z)
        let fraction = min(max(simd_dot(center - a, segment) / lengthSquared, 0), 1)
        let contact = a + segment * fraction
        guard simd_distance(center, contact) < CubeSettlement.side / 2 + 0.04 else { return nil }
        let speed = min(sqrt(lengthSquared) / Float(elapsed) * 0.65, 2)
        let velocity = simd_normalize(segment) * speed
        return Hit(velocityChange: [velocity.x, min(0.25, speed * 0.12), velocity.y],
                   contactOffset: [contact.x - center.x, CubeSettlement.side * (0.025 / 0.12), contact.y - center.y])
    }
}
