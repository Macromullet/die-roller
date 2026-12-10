import Foundation
import Testing

@MainActor
struct TrayPreferencesTests {
    @Test func unknownStoredChoicesFallBackIndependently() throws {
        let name = "RollRoom.PreferenceTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        defaults.set("retired-material", forKey: "tray.diceMaterial")
        defaults.set("glass", forKey: "tray.tableSurface")
        defaults.set(Double.infinity, forKey: "tray.gravity")
        let store = PreferenceStore(defaults: defaults)
        #expect(store.value.diceMaterial == .ivory)
        #expect(store.value.tableSurface == .glass)
        #expect(store.value.gravity == 1)
        #expect(store.value.hapticsEnabled)
    }

    @Test func selectionsSurviveRelaunchAndRestore() throws {
        let name = "RollRoom.PreferenceTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let store = PreferenceStore(defaults: defaults)
        store.value = TrayPreferences(theme: .candyShop, diceMaterial: .gummy, tableSurface: .glass,
                                      lighting: .moonlight, gravity: 0, hapticsEnabled: false)
        #expect(PreferenceStore(defaults: defaults).value == store.value)
        store.value = TrayPreferences()
        #expect(PreferenceStore(defaults: defaults).value == TrayPreferences())
    }

    @Test func gravityLandmarksAndModes() {
        var value = TrayPreferences()
        value.gravitySliderPosition = 0
        #expect(value.isZeroGravity)
        #expect(value.gravityAcceleration == 0)
        value.gravitySliderPosition = 1
        #expect(value.gravity == 1)
        #expect(abs(value.gravityAcceleration - 9.81) < 0.001)
        value.gravitySliderPosition = 2
        #expect(value.isBlackHole)
        value.gravity = 0.165
        #expect(!value.isZeroGravity && !value.isBlackHole)
        #expect(abs(value.gravityAcceleration - 1.61865) < 0.001)
    }

    @Test(arguments: [0.0, 0.165, 1, 2.53, 8])
    func sliderRoundTrips(_ gravity: Double) {
        var value = TrayPreferences(gravity: gravity)
        let position = value.gravitySliderPosition
        value.gravitySliderPosition = position
        #expect(abs(value.gravity - gravity) < 0.000001)
    }

    @Test func corruptedGravityIsBounded() {
        #expect(TrayPreferences.validGravity(.nan) == 1)
        #expect(TrayPreferences.validGravity(-20) == 0)
        #expect(TrayPreferences.validGravity(100) == 8)
    }

    @Test func materialsHaveDifferentPhysicalIdentities() {
        #expect(DiceMaterial.steel.mass > DiceMaterial.ivory.mass)
        #expect(DiceMaterial.wood.mass < DiceMaterial.ivory.mass)
        #expect(DiceMaterial.gummy.restitution > DiceMaterial.steel.restitution)
        #expect(TableSurface.felt.friction > TableSurface.glass.friction)
        #expect(TableSurface.glass.restitution > TableSurface.felt.restitution)
    }
}
