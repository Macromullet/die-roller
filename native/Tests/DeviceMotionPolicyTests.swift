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
        #expect(simd_length(response.shakeAcceleration) <= 3 * 6.5 * 1.6)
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

    @Test func downwardReversalLiftsDiceAndThenGravityBringsThemBack() throws {
        var policy = DeviceMotionPolicy()
        _ = policy.update(sample(0))
        let step = 1.0 / 60
        var height: Float = 0
        var velocity: Float = 0
        var peak: Float = 0
        for tick in 1...90 {
            // Lift for 100 ms, pull down for 200 ms, then hold the phone still.
            let normal: Float = tick <= 6 ? 1 : (tick <= 18 ? -1 : 0)
            let value = try response(&policy, sample(Double(tick) * step,
                                                     acceleration: [0, 0, normal]))
            #expect(value.shakeAcceleration.x == 0)
            #expect(value.shakeAcceleration.z == 0)
            velocity += (value.gravity.y + value.shakeAcceleration.y) * value.impulseDuration
            height += velocity * value.impulseDuration
            if height < 0 { height = 0; velocity = 0 }
            let ceilingTravel: Float = 1.6 - CubeSettlement.side
            if height > ceilingTravel {
                height = ceilingTravel
                velocity = -abs(velocity) * 0.3
            }
            peak = max(peak, height)
        }
        // A simple floor-and-ceiling model checks meaningful lift, not just the sign
        // of a force. RealityKit still owns collisions and tumbling in the app.
        #expect(peak > 0.25)
        #expect(peak < 1.60 - CubeSettlement.side)
        #expect(height == 0)
        #expect(velocity == 0)
    }

    @Test func smallNormalHandTremorDoesNotOvercomeGravity() throws {
        var policy = DeviceMotionPolicy()
        for tick in 1...60 {
            let value = try response(&policy, sample(Double(tick) / 60,
                acceleration: [0, 0, tick.isMultiple(of: 2) ? 0.05 : -0.05]))
            #expect(value.gravity.y + value.shakeAcceleration.y < 0)
            #expect(!value.shouldBeginRoll)
        }
    }

    @Test func sensorIntervalsDriveImpulsesAndPauseDoesNotAccumulateForce() throws {
        var policy = DeviceMotionPolicy()
        _ = policy.update(sample(1))
        let next = try response(&policy, sample(1 + 1.0 / 30))
        #expect(abs(next.impulseDuration - 1.0 / 30) < 0.0001)
        let resumed = try response(&policy, sample(5))
        #expect(resumed.impulseDuration == 0.02)
        #expect(resumed.shakeAcceleration == .zero)
    }

    @Test func extremeNormalShakeRemainsBounded() throws {
        var policy = DeviceMotionPolicy()
        for tick in 1...60 {
            let value = try response(&policy, sample(Double(tick) / 60,
                                                     acceleration: [0, 0, -100]))
            #expect(value.shakeAcceleration.y > 0)
            #expect(simd_length(value.shakeAcceleration) <= 3 * 9.81 * 2.4 + 0.001)
        }
    }

}
