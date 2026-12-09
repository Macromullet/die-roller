import Testing
import simd

struct CubeSettlementTests {
    private func snapshot(position: SIMD3<Float> = [0, CubeSettlement.side / 2, 0],
                          orientation: SIMD4<Float> = [0, 0, 0, 1],
                          speed: Float = 0, spin: Float = 0) -> CubeSettlement.Snapshot {
        .init(position: position, orientation: orientation,
              linearVelocity: [speed, 0, 0], angularVelocity: [0, spin, 0])
    }

    @Test func stationaryInvalidDiceRequestRetryWithinOneSecond() {
        var tracker = CubeSettlement.Tracker()
        let perched = [snapshot(position: [0, 0.18, 0])]
        for _ in 0..<8 {
            #expect(tracker.update(perched, elapsed: 0.1) == nil)
            #expect(!tracker.stoppedWithoutResult)
        }
        for _ in 0..<2 { #expect(tracker.update(perched, elapsed: 0.1) == nil) }
        #expect(tracker.stoppedWithoutResult)
    }

    @Test func slowTranslationAndRotationDoNotTriggerEarlyRetry() {
        for rotating in [false, true] {
            var tracker = CubeSettlement.Tracker()
            for index in 0..<30 {
                let position: SIMD3<Float> = rotating ? [0, 0.18, 0] : [Float(index) * 0.0003, 0.18, 0]
                let orientation = simd_quatf(angle: rotating ? Float(index) * 0.005 : 0, axis: [0, 1, 0]).vector
                _ = tracker.update([snapshot(position: position, orientation: orientation)], elapsed: 0.1)
                #expect(!tracker.stoppedWithoutResult)
            }
        }
    }

    @Test func retryDetectionRequiresContinuousCompleteObservations() {
        var tracker = CubeSettlement.Tracker()
        let perched = [snapshot(position: [0, 0.18, 0])]
        for _ in 0..<7 { _ = tracker.update(perched, elapsed: 0.1) }
        _ = tracker.update(perched, elapsed: 1)
        #expect(!tracker.stoppedWithoutResult)
        for _ in 0..<7 { _ = tracker.update(perched, elapsed: 0.1) }
        _ = tracker.update([], elapsed: 0.1)
        #expect(!tracker.stoppedWithoutResult)
        _ = tracker.update(perched, elapsed: 0.1)
        #expect(!tracker.stoppedWithoutResult)
    }

    @Test func readsQuietFloorPose() {
        #expect(CubeSettlement.outcome(for: snapshot()) != nil)
    }

    @Test func rejectsMovingAirbornePerchedEscapedAndInvalidDice() {
        #expect(CubeSettlement.outcome(for: snapshot(speed: 0.02)) == nil)
        #expect(CubeSettlement.outcome(for: snapshot(spin: 0.1)) == nil)
        for position: SIMD3<Float> in [[0, 0.2, 0], [0.62, 0.3, 0], [0.7, CubeSettlement.side / 2, 0],
                                      [0, -CubeSettlement.side / 2, 0], [.nan, CubeSettlement.side / 2, 0]] {
            #expect(CubeSettlement.outcome(for: snapshot(position: position)) == nil)
        }
        #expect(CubeSettlement.outcome(for: snapshot(orientation: .zero)) == nil)
        let tilted = simd_quatf(angle: .pi / 4, axis: [1, 0, 0]).vector
        #expect(CubeSettlement.outcome(for: snapshot(orientation: tilted)) == nil)
    }

    @Test func requiresWholeRollQuietForHalfSecond() {
        var tracker = CubeSettlement.Tracker()
        let dice = [snapshot(), snapshot(position: [0.2, CubeSettlement.side / 2, 0])]
        for _ in 0..<5 { #expect(tracker.update(dice, elapsed: 0.1) == nil) }
        #expect(tracker.update(dice, elapsed: 0.1)?.count == 2)
    }

    @Test func motionAndSamplingGapsResetQuietWindow() {
        var tracker = CubeSettlement.Tracker()
        let quiet = [snapshot()]
        for _ in 0..<5 { _ = tracker.update(quiet, elapsed: 0.1) }
        #expect(tracker.update([snapshot(speed: 1)], elapsed: 0.1) == nil)
        for _ in 0..<5 { #expect(tracker.update(quiet, elapsed: 0.1) == nil) }
        #expect(tracker.update(quiet, elapsed: 2) == nil)
        #expect(tracker.update(quiet, elapsed: 0.1) == nil)
        #expect(tracker.update([], elapsed: 0.1) == nil)
    }
}
