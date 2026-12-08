import Testing
import simd

struct FingerPushTests {
    private let portrait = TrayViewport(width: 390, height: 844)

    @Test func directionAndSpeedDetermineImpulse() throws {
        let slow = try #require(FingerPush.hit(from: [0.45, 0.5], to: [0.55, 0.5], elapsed: 0.15,
                                              diePosition: [0, 0.06, 0], viewport: portrait))
        let fast = try #require(FingerPush.hit(from: [0.45, 0.5], to: [0.55, 0.5], elapsed: 0.04,
                                              diePosition: [0, 0.06, 0], viewport: portrait))
        #expect(slow.velocityChange.x > 0)
        #expect(slow.velocityChange.z == 0)
        #expect(fast.velocityChange.x > slow.velocityChange.x)
        #expect(fast.velocityChange.x <= 2.00001)
        let reverse = try #require(FingerPush.hit(from: [0.55, 0.5], to: [0.45, 0.5], elapsed: 0.04,
                                                 diePosition: [0, 0.06, 0], viewport: portrait))
        #expect(reverse.velocityChange.x < 0)
        #expect(abs(reverse.velocityChange.x + fast.velocityChange.x) < 0.001)
    }

    @Test func verticalSwipeTracksScreenDownInBothOrientations() throws {
        for viewport in [portrait, TrayViewport(width: 844, height: 390)] {
            let hit = try #require(FingerPush.hit(from: [0.5, 0.45], to: [0.5, 0.55], elapsed: 0.05,
                                                 diePosition: [0, 0.06, 0], viewport: viewport))
            #expect(hit.velocityChange.z > 0)
            #expect(hit.velocityChange.x == 0)
            #expect(hit.velocityChange.y <= 0.25)
        }
    }

    @Test func missesStationaryAndInvalidSamplesDoNotPushDice() {
        #expect(FingerPush.hit(from: [0.1, 0.1], to: [0.2, 0.1], elapsed: 0.1,
                              diePosition: [0, 0.06, 0], viewport: portrait) == nil)
        #expect(FingerPush.hit(from: [0.5, 0.5], to: [0.5, 0.5], elapsed: 0.1,
                              diePosition: [0, 0.06, 0], viewport: portrait) == nil)
        for elapsed in [0.0, -0.1, 1, .nan] {
            #expect(FingerPush.hit(from: [0.45, 0.5], to: [0.55, 0.5], elapsed: elapsed,
                                  diePosition: [0, 0.06, 0], viewport: portrait) == nil)
        }
    }

    @Test func extremeFlickIsBoundedAndOffCenterHitAddsTorque() throws {
        let hit = try #require(FingerPush.hit(from: [0.4, 0.51], to: [0.6, 0.51], elapsed: 0.001,
                                             diePosition: [0, 0.06, 0], viewport: portrait))
        #expect(abs(hit.velocityChange.x - 2) < 0.00001)
        #expect(hit.velocityChange.y <= 0.25)
        #expect(simd_length(simd_cross(hit.contactOffset, hit.velocityChange)) > 0)
    }
}
