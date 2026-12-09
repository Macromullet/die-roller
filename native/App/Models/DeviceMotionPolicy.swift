import simd

nonisolated enum TrayMode: String, CaseIterable, Sendable {
    case standard
    case interactive
}

/// Core Motion values expressed in the display's coordinates, in g and rad/s.
nonisolated struct DeviceMotionSample: Sendable {
    let timestamp: Double
    let gravity: SIMD3<Float>
    let acceleration: SIMD3<Float>
    let rotationRate: SIMD3<Float>
}

nonisolated struct DeviceMotionPolicy {
    struct Response {
        let gravity: SIMD3<Float>
        let shakeAcceleration: SIMD3<Float>
        let impulseDuration: Float
        let isFaceUpAndStill: Bool
        let shouldBeginRoll: Bool
    }

    private var previousTimestamp: Double?
    private var referenceGravity: SIMD3<Float>?
    private var filteredShake = SIMD3<Float>.zero

    // Display x points right, y toward the top, z toward the viewer.
    // Scene y points toward the viewer and z toward the bottom of the display.
    static func sceneVector(_ vector: SIMD3<Float>) -> SIMD3<Float> {
        [vector.x, vector.z, -vector.y]
    }

    mutating func update(_ sample: DeviceMotionSample) -> Response? {
        let values = [sample.gravity, sample.acceleration, sample.rotationRate]
        guard sample.timestamp.isFinite,
              values.allSatisfy({ $0.x.isFinite && $0.y.isFinite && $0.z.isFinite }),
              (0.5...1.5).contains(simd_length(sample.gravity)) else { return nil }
        if let previousTimestamp, sample.timestamp <= previousTimestamp { return nil }
        let delta = previousTimestamp.map { sample.timestamp - $0 } ?? 0.02
        if delta > 0.25 { filteredShake = .zero }
        previousTimestamp = sample.timestamp
        if referenceGravity == nil { referenceGravity = sample.gravity }
        let magnitude = simd_length(sample.acceleration)
        let bounded = magnitude > 3 ? sample.acceleration * (3 / magnitude) : sample.acceleration
        // Keep lateral smoothing, but preserve brief reversals along the screen normal.
        // A downward acceleration of the tray must leave the dice airborne.
        let interval = min(delta, 0.1)
        let lateralAlpha = Float(1 - exp(-interval / 0.06))
        let normalAlpha = Float(1 - exp(-interval / 0.015))
        filteredShake += (bounded - filteredShake) * SIMD3(lateralAlpha, lateralAlpha, normalAlpha)
        // Core Motion reports g. Use near-Earth acceleration for vertical motion,
        // with a playful 2.4× normal-axis assist against our softer 6.5 m/s² gravity.
        // Strong shakes also amplify lateral motion; gentle tilts retain their feel.
        let vigorousGain = 1 + min(max(magnitude - 0.2, 0), 0.8) * 0.75
        let shakeAcceleration = -Self.sceneVector(filteredShake) * SIMD3<Float>(6.5 * vigorousGain, 9.81 * 2.4, 6.5 * vigorousGain)
        let meaningfulMotion = magnitude > 0.18 || simd_length(sample.rotationRate) > 0.45 ||
            simd_distance(sample.gravity, referenceGravity ?? sample.gravity) > 0.18
        return Response(
            gravity: Self.sceneVector(sample.gravity) * 6.5,
            shakeAcceleration: shakeAcceleration,
            // Integrate each accepted sensor sample once, independent of render rate.
            // Never integrate across a pause or missing sensor stream.
            impulseDuration: Float(delta > 0.25 ? 0.02 : min(delta, 0.05)),
            isFaceUpAndStill: sample.gravity.z < -0.96 && magnitude < 0.08 &&
                simd_length(sample.rotationRate) < 0.15 && simd_length(filteredShake) < 0.08,
            shouldBeginRoll: meaningfulMotion
        )
    }

    mutating func markRecorded(_ sample: DeviceMotionSample) {
        referenceGravity = sample.gravity
    }
}
