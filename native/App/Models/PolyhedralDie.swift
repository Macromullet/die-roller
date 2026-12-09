import simd

/// Immutable reference geometry, shared by rendering, collision, and settlement.
nonisolated struct PolyhedralDie: Sendable {
    struct Face: Sendable {
        let normal: SIMD3<Float>
        let center: SIMD3<Float>
        let labelRadius: Float
        let value: Int
    }

    struct Surface: Sendable {
        let normal: SIMD3<Float>
        let vertices: [SIMD3<Float>]
    }

    let vertices: [SIMD3<Float>]
    let faces: [Face]
    let surfaces: [Surface]

    /// Keep only the numbered face planes in the physics hull. Decorative bevel
    /// strips introduce extra unnumbered support faces where the solver can sleep.
    /// The render mesh retains its bevels; its main faces match this hull exactly.
    var collisionVertices: [SIMD3<Float>] { vertices }
}
