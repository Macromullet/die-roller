import Testing
import simd

struct TrayViewportTests {
    @Test func portraitAndLandscapeKeepDiceScaleAndMatchDisplay() {
        for dimensions in [(390.0, 844.0), (844.0, 390.0), (1024.0, 1366.0)] {
            let viewport = TrayViewport(width: dimensions.0, height: dimensions.1)
            #expect(abs(viewport.scale.x / viewport.scale.z - Float(dimensions.0 / dimensions.1)) < 0.001)
            #expect(min(viewport.scale.x, viewport.scale.z) == 1)
            #expect(viewport.scale.y == 1)
            // The rim fills the vertical field of view; its aspect matches the display.
            let visibleHalfHeight = (viewport.cameraHeight - 0.22) * tan(Float.pi * 21 / 180)
            #expect(visibleHalfHeight >= 0.68 * viewport.scale.z - 0.001)
        }
    }

    @Test func invalidSizesHaveFiniteSafeFallback() {
        for dimensions in [(0.0, 0.0), (Double.nan, 4.0), (4.0, Double.infinity), (-1.0, 3.0)] {
            let viewport = TrayViewport(width: dimensions.0, height: dimensions.1)
            #expect(viewport.scale == SIMD3<Float>(repeating: 1))
            #expect(viewport.cameraHeight.isFinite)
        }
    }

    @Test func rectangularFloorScoresBeyondClassicBoundsButNotOutsideWalls() {
        let viewport = TrayViewport(width: 390, height: 844)
        func snapshot(_ position: SIMD3<Float>) -> CubeSettlement.Snapshot {
            .init(position: position, orientation: [0, 0, 0, 1],
                  linearVelocity: .zero, angularVelocity: .zero)
        }
        let nearEnd = snapshot([0, CubeSettlement.side / 2, 1])
        #expect(CubeSettlement.outcome(for: nearEnd) == nil)
        #expect(CubeSettlement.outcome(for: nearEnd, halfExtents: viewport.halfExtents) != nil)
        let outside = snapshot([0, CubeSettlement.side / 2, viewport.halfExtents.y])
        #expect(CubeSettlement.outcome(for: outside, halfExtents: viewport.halfExtents) == nil)
        #expect(CubeSettlement.outcome(for: snapshot([0.58, CubeSettlement.side / 2, 0]), halfExtents: viewport.halfExtents) == nil)
        var tracker = CubeSettlement.Tracker()
        var result: [DieOutcome]?
        for _ in 0..<7 { result = tracker.update([nearEnd], elapsed: 0.1, halfExtents: viewport.halfExtents) }
        #expect(result != nil)
    }
}
