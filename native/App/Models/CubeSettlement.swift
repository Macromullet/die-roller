import simd

/// Meter-based tolerances for the first D6 physics slice.
nonisolated enum CubeSettlement {
    static let side: Float = 0.12
    static let trayHalfWidth: Float = 0.6

    struct Snapshot: Sendable {
        let position: SIMD3<Float>
        let orientation: SIMD4<Float>
        let linearVelocity: SIMD3<Float>
        let angularVelocity: SIMD3<Float>
    }

    static func outcome(for snapshot: Snapshot,
                        halfExtents: SIMD2<Float> = .init(repeating: trayHalfWidth)) -> DieOutcome? {
        let components = [snapshot.position.x, snapshot.position.y, snapshot.position.z,
                          snapshot.linearVelocity.x, snapshot.linearVelocity.y, snapshot.linearVelocity.z,
                          snapshot.angularVelocity.x, snapshot.angularVelocity.y, snapshot.angularVelocity.z]
        guard components.allSatisfy(\.isFinite),
              simd_length(snapshot.linearVelocity) < 0.015,
              simd_length(snapshot.angularVelocity) < 0.08,
              halfExtents.x.isFinite, halfExtents.y.isFinite,
              abs(snapshot.position.x) < halfExtents.x - side / 2,
              abs(snapshot.position.z) < halfExtents.y - side / 2,
              abs(snapshot.position.y - side / 2) < 0.006,
              let reading = FaceScoring.read(kind: .d6, orientation: SIMD4<Double>(snapshot.orientation)),
              reading.isFaceUp else { return nil }
        return reading.outcome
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

        mutating func update(_ snapshots: [Snapshot], elapsed: Double,
                             halfExtents: SIMD2<Float> = .init(repeating: trayHalfWidth)) -> [DieOutcome]? {
            observeMotion(snapshots, elapsed: elapsed)
            let outcomes = snapshots.compactMap { CubeSettlement.outcome(for: $0, halfExtents: halfExtents) }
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
