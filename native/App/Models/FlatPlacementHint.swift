/// A one-time prompt for a box opened while the device is upright or face-down.
nonisolated struct FlatPlacementHint {
    private var hasBeenFaceUp = false
    private(set) var isVisible = false

    mutating func update(gravityZ: Float) {
        guard gravityZ.isFinite else { return }
        if gravityZ < -0.96 { hasBeenFaceUp = true }
        isVisible = !hasBeenFaceUp && gravityZ > -0.85
    }
}
