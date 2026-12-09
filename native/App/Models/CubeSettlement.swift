import simd

/// Shared meter-based settlement checks for cubes and convex polyhedral dice.
nonisolated enum CubeSettlement {
    static let side: Float = 0.18
    static let trayHalfWidth: Float = 0.6

    struct Snapshot: Sendable {
        let position: SIMD3<Float>
        let orientation: SIMD4<Float>
        let linearVelocity: SIMD3<Float>
        let angularVelocity: SIMD3<Float>
    }

    static func outcome(for snapshot: Snapshot, kind: DieKind = .d6,
                        halfExtents: SIMD2<Float> = .init(repeating: trayHalfWidth)) -> DieOutcome? {
        let components = [snapshot.position.x, snapshot.position.y, snapshot.position.z,
                          snapshot.linearVelocity.x, snapshot.linearVelocity.y, snapshot.linearVelocity.z,
                          snapshot.angularVelocity.x, snapshot.angularVelocity.y, snapshot.angularVelocity.z]
        guard components.allSatisfy(\.isFinite),
              simd_length(snapshot.linearVelocity) < 0.015,
              simd_length(snapshot.angularVelocity) < 0.08,
              halfExtents.x.isFinite, halfExtents.y.isFinite,
              let reading = FaceScoring.read(kind: kind, orientation: SIMD4<Double>(snapshot.orientation)),
              reading.isFaceUp else { return nil }
        let rotation = simd_quatf(vector: normalize(snapshot.orientation))
        let points = collisionVertices(for: kind).map { rotation.act($0) + snapshot.position }
        guard let lowest = points.map(\.y).min(), abs(lowest) < 0.006,
              points.allSatisfy({ abs($0.x) < halfExtents.x + 0.005 && abs($0.z) < halfExtents.y + 0.005 })
        else { return nil }
        return reading.outcome
    }

    static func collisionVertices(for kind: DieKind) -> [SIMD3<Float>] {
        if let shape = DieShapeCatalog.shape(for: kind) { return shape.collisionVertices }
        return [-1, 1].flatMap { x in [-1, 1].flatMap { y in [-1, 1].map { z in
            SIMD3<Float>(Float(x), Float(y), Float(z)) * (side / 2)
        } } }
    }

    static func restingHeight(kind: DieKind, orientation: simd_quatf) -> Float {
        -(collisionVertices(for: kind).map { orientation.act($0).y }.min() ?? -side / 2)
    }

    struct Tracker {
        private var quietTime: Double = 0
        private var previous: [DieOutcome] = []
        private var stillTime: Double = 0
        private var anchors: [Snapshot] = []
        private(set) var stoppedWithoutResult = false

        /// Compare against the start of the quiet window, so slow cumulative
        /// movement cannot masquerade as a series of motionless frames.
        private mutating func observeMotion(_ snapshots: [Snapshot], elapsed: Double) {
            stoppedWithoutResult = false
            guard !snapshots.isEmpty, elapsed.isFinite, elapsed > 0, elapsed <= 0.15 else {
                anchors = []
                stillTime = 0
                return
            }
            let unchanged = snapshots.count == anchors.count &&
                zip(snapshots, anchors).allSatisfy { current, anchor in
                    let q = current.orientation
                    let a = anchor.orientation
                    guard q.x.isFinite, q.y.isFinite, q.z.isFinite, q.w.isFinite,
                          simd_length(q) > 0.001, simd_length(a) > 0.001 else { return false }
                    // Within 1 mm and about 1 degree for the entire window.
                    return simd_distance(current.position, anchor.position) < 0.001 &&
                        abs(dot(normalize(q), normalize(a))) > 0.999962
                }
            if unchanged {
                stillTime += elapsed
            } else {
                anchors = snapshots
                stillTime = 0
            }
            stoppedWithoutResult = stillTime >= 0.8
        }

        mutating func update(_ snapshots: [Snapshot], elapsed: Double, kind: DieKind = .d6,
                             halfExtents: SIMD2<Float> = .init(repeating: trayHalfWidth)) -> [DieOutcome]? {
            observeMotion(snapshots, elapsed: elapsed)
            let outcomes = snapshots.compactMap { CubeSettlement.outcome(for: $0, kind: kind, halfExtents: halfExtents) }
            guard !snapshots.isEmpty, outcomes.count == snapshots.count,
                  elapsed.isFinite, elapsed > 0, elapsed <= 0.15 else {
                quietTime = 0
                previous = []
                return nil
            }
            quietTime = outcomes == previous ? quietTime + elapsed : 0
            previous = outcomes
            return quietTime >= 0.5 ? outcomes : nil
        }
    }
}
