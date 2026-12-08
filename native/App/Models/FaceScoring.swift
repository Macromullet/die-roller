import simd

/// A scored face's outward unit normal in the die's local coordinate space.
nonisolated struct DieFace: Sendable {
    let normal: SIMD3<Double>
    let outcome: DieOutcome
}

nonisolated struct FaceReading: Equatable, Sendable {
    let faceIndex: Int
    let outcome: DieOutcome
    let alignment: Double

    /// Alignment alone does not imply the die has stopped moving or is in the tray.
    var isFaceUp: Bool { alignment >= 0.986 }
}

nonisolated enum FaceScoring {
    /// Reads a pose, without deciding whether the whole roll has settled.
    /// Components are x, y, z, w, matching both the reference and simd quaternions.
    static func read(kind: DieKind, orientation: SIMD4<Double>) -> FaceReading? {
        guard orientation.x.isFinite, orientation.y.isFinite,
              orientation.z.isFinite, orientation.w.isFinite else { return nil }
        // Scale first so normalization also handles very large or small finite inputs.
        let scale = max(abs(orientation.x), abs(orientation.y),
                        abs(orientation.z), abs(orientation.w))
        guard scale > 0 else { return nil }
        let scaled = orientation / scale
        let rotation = simd_quatd(vector: scaled / simd_length(scaled))
        var best: FaceReading?
        for (index, face) in DieCatalog.faces(for: kind).enumerated() {
            let alignment = rotation.act(face.normal).y
            // Strict comparison preserves the first face for an exact tie.
            if best == nil || alignment > (best?.alignment ?? -.infinity) {
                best = FaceReading(faceIndex: index, outcome: face.outcome, alignment: alignment)
            }
        }
        return best
    }
}
