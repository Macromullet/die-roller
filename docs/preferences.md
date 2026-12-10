# Materials and playful environments

Work branch: `feature/material-preferences`, based on `main`. This iteration
does not change the build already submitted to App Review.

## User choices

- Tray themes: Classic, Cloud Castle, Candy Shop. Themes change the rails and
  the illustrated felt playmat; wood, glass, and steel retain their surface finish.
- Dice: ivory, steel, rubber, wood, translucent gummy. Color dice preserve their
  face colors while adopting the finish and physics.
- Surfaces: felt, lacquered wood, backed smoked glass, steel.
- Lighting: Studio, Golden hour, Moonlight, Spotlight.
- Gravity slider: Zero G at the left, Earth at the midpoint, Black Hole at the
  right. Moon and Jupiter buttons jump to familiar reference values.
- Roll haptics and restore defaults.

## Native architecture

`TrayPreferences` is an Equatable value snapshot. `PreferenceStore` owns it
on the main actor and persists individual stable identifiers in UserDefaults.
Unknown identifiers fall back independently, and invalid gravity values are
bounded. SwiftUI edits the snapshot through bindings. Unlike a C# mutable reference
object, modifying a nested field writes the struct back through the store,
triggering persistence and Observation.

Rendering remains in DiceScene and TrayMaterials. Cached procedural textures
provide wood grain, felt normals, clouds/stars, and confetti without new assets
or dependencies. RealityKit materials govern light response; physics materials
separately govern friction and restitution. Material choices tie those properties
together. Mass and inertia are generated from the collision shape; gravity remains
independent of mass. Device acceleration impulses scale with mass, while the same
finger impulse moves a heavier die less.

These are play-tuned material profiles, not measured material samples. Gummy uses
transparency, subsurface scattering, and clearcoat; it is still a rigid collision
body, not a soft-body simulation. Smoked glass is modeled with an opaque backing.
The renderer does not implement ray tracing or volumetric refraction.

## Gravity and special modes

Earth is 9.81 m/s², Moon approximately 0.165 times Earth, and Jupiter approximately
2.53 times Earth. The piecewise slider preserves Earth at its midpoint.
Sources: [NASA Moon fact sheet](https://nssdc.gsfc.nasa.gov/planetary/factsheet/moonfact.html)
and [JPL planetary physical parameters](https://ssd.jpl.nasa.gov/planets/phys_par.html).

Zero G is free play, with no scoring or history insertion. The roll button can
relaunch dice without waiting for settlement. The invisible enclosure contains
airborne dice in Classic mode too.

Black Hole is a playful endpoint, not physical gravity: a shared world entity
containing the tray and dice shrinks with an accelerating twist over 1.6 seconds.
Physics pauses during collapse. Another throw resets and repeats the effect;
changing gravity restores the tray. No fabricated result enters history.
Reduce Motion removes the twist and shortens the transition.

Ordinary gravity still uses physical face scoring. Low-gravity launch speeds are
bounded to keep dice within the scene, and the roll deadline can extend to 12 seconds.
Stationary invalid poses still trigger the existing early retry detection.

## Validation

- iPhone build succeeds.
- 134 Swift Testing cases pass, including new persistence, fallback, gravity mapping,
  and material-identity checks.
- Simulator verification covers preferences, gravity shortcuts, Zero G relaunch,
  repeatable whole-tray collapse, restoration of gravity, and a correctly scored
  Earth-gravity throw. Both illustrated themes, D12 material changes, preference
  persistence across relaunch, and restore defaults were also verified.
- Physical-device motion and subjective material feel need an iPhone play-test.

The privacy manifest declares UserDefaults access solely for this app's preferences
(CA92.1); the privacy policy describes local settings storage.
