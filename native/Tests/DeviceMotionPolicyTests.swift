import Testing
import simd

struct DeviceMotionPolicyTests {
    private func sample(_ time: Double = 1, gravity: SIMD3<Float> = [0, 0, -1],
                        acceleration: SIMD3<Float> = .zero,
                        rotation: SIMD3<Float> = .zero) -> DeviceMotionSample {
        .init(timestamp: time, gravity: gravity, acceleration: acceleration, rotationRate: rotation)
    }

    private func response(_ policy: inout DeviceMotionPolicy, _ sample: DeviceMotionSample) throws -> DeviceMotionPolicy.Response {
        let result = policy.update(sample)
        return try #require(result)
    }

    @Test func screenAxesMapToBoxFloorAndFourWalls() {
        #expect(DeviceMotionPolicy.sceneVector([0, 0, -1]) == [0, -1, 0])
        #expect(DeviceMotionPolicy.sceneVector([1, 0, 0]) == [1, 0, 0])
        #expect(DeviceMotionPolicy.sceneVector([-1, 0, 0]) == [-1, 0, 0])
        #expect(DeviceMotionPolicy.sceneVector([0, 1, 0]) == [0, 0, -1])
        #expect(DeviceMotionPolicy.sceneVector([0, -1, 0]) == [0, 0, 1])
        #expect(DeviceMotionPolicy.sceneVector([0, 0, 1]) == [0, 1, 0])
    }

    @Test func faceUpStillBoxDoesNotStartOrDuplicateRolls() throws {
        var policy = DeviceMotionPolicy()
        let first = try response(&policy, sample())
        #expect(first.isFaceUpAndStill)
        #expect(!first.shouldBeginRoll)
        #expect(first.gravity == [0, -6.5, 0])
        #expect(first.shakeAcceleration == .zero)
        policy.markRecorded(sample())
        for tick in 1...60 {
            let next = try response(&policy, sample(1 + Double(tick) / 60))
            #expect(!next.shouldBeginRoll)
        }
    }

    @Test func slowTiltArmsRollButSideAndLidCannotScore() throws {
        var policy = DeviceMotionPolicy()
        _ = policy.update(sample())
        let side = try response(&policy, sample(1.02, gravity: [1, 0, 0]))
        #expect(side.shouldBeginRoll)
        #expect(!side.isFaceUpAndStill)
        let inverted = try response(&policy, sample(1.04, gravity: [0, 0, 1]))
        #expect(!inverted.isFaceUpAndStill)
    }

    @Test func shakeOpposesContainerTranslationAndIsBounded() throws {
        var policy = DeviceMotionPolicy()
        let response = try response(&policy, sample(acceleration: [100, 0, 0]))
        #expect(response.shakeAcceleration.x < 0)
        #expect(simd_length(response.shakeAcceleration) <= 3 * 6.5)
        #expect(response.shouldBeginRoll)
        #expect(!response.isFaceUpAndStill)
    }

    @Test func rejectsInvalidAndOutOfOrderSamples() {
        var policy = DeviceMotionPolicy()
        #expect(policy.update(sample(gravity: [.nan, 0, 0])) == nil)
        #expect(policy.update(sample(gravity: .zero)) == nil)
        #expect(policy.update(sample(.nan)) == nil)
        _ = policy.update(sample())
        #expect(policy.update(sample()) == nil)
        #expect(policy.update(sample(0.5)) == nil)
    }

    @Test func motionMustSubsideBeforeRecordingAndRearmsAfterNewShake() throws {
        var policy = DeviceMotionPolicy()
        _ = policy.update(sample(acceleration: [1, 0, 0]))
        let immediate = try response(&policy, sample(1.02))
        #expect(!immediate.isFaceUpAndStill)
        var last = immediate
        for tick in 2...60 {
            last = try response(&policy, sample(1 + Double(tick) * 0.02))
        }
        #expect(last.isFaceUpAndStill)
        policy.markRecorded(sample(2.2))
        let shake = try response(&policy, sample(2.22, acceleration: [0, 1, 0]))
        #expect(shake.shouldBeginRoll)
    }

    @Test func longGapDropsOldShakeFilter() throws {
        var policy = DeviceMotionPolicy()
        _ = policy.update(sample(acceleration: [2, 0, 0]))
        let resumed = try response(&policy, sample(5))
        #expect(resumed.shakeAcceleration == .zero)
        #expect(resumed.isFaceUpAndStill)
    }
}
