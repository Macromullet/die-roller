import Testing

struct FlatPlacementHintTests {
    @Test func uprightEntryPromptsUntilLaidFlatThenStaysDismissed() {
        var hint = FlatPlacementHint()
        hint.update(gravityZ: 0)
        #expect(hint.isVisible)
        hint.update(gravityZ: -1)
        #expect(!hint.isVisible)
        hint.update(gravityZ: 0)
        #expect(!hint.isVisible)
    }

    @Test func flatEntryNeedsNoPromptAndFaceDownDoes() {
        var flat = FlatPlacementHint()
        flat.update(gravityZ: -1)
        #expect(!flat.isVisible)
        var upsideDown = FlatPlacementHint()
        upsideDown.update(gravityZ: 1)
        #expect(upsideDown.isVisible)
    }
}
