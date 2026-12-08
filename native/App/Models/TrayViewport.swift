import Foundation

/// The short edge keeps the classic tray's meter scale; only the box stretches.
nonisolated struct TrayViewport: Equatable, Sendable {
    let scale: SIMD3<Float>
    let cameraHeight: Float
    var halfExtents: SIMD2<Float> { [0.6 * scale.x, 0.6 * scale.z] }

    init(width: Double, height: Double) {
        let aspect = width.isFinite && height.isFinite && width > 0 && height > 0
            ? Float(min(max(width / height, 0.25), 4)) : 1
        scale = [max(aspect, 1), 1, max(1 / aspect, 1)]
        // Place the top of the wooden rim at the display edges (vertical 42° FOV).
        cameraHeight = 0.22 + 0.68 * scale.z / tan(21 * .pi / 180)
    }
}
