# Roll Room: characterization and phased migration

Status: architecture reviewed and continuation authorized, 7 December 2026. Domain characterization and native session UI are implemented; native RealityKit physics supports D6, Colors, D8, D10, and D12 for the iPhone-only initial release. D20 is implemented but deferred pending issue #7. V1 omits Skip animation.

V1 scope decision: Skip animation is excluded. Do not implement its control, accelerated simulation, parity tests or an acceleration feasibility spike. The unchanged web reference retains the feature.

## 1. What parity means

Preserve legal selections, upward-face mapping, outcome ordering and totals, recovery-before-scoring, history rules, command guards and renderer-independent results. Adapt the meaningful physics regressions to RealityKit; the native solver replaces the JavaScript solver by design. Do not require pixel-identical rendering, identical sound waveforms, browser frame timing, or identical unseeded rolls. Document any intentional behavioral difference before accepting it.

Each milestone ends with a working demonstration, relevant tests/builds and a short technical lesson. Small testable increments take priority over quickly producing a superficially complete dice screen.

## 2. Characterization strategy

### Freeze and observe the oracle

Keep `web/` read-only. At the approved characterization milestone, record hashes of reference files and record tool/runtime versions. Add any export harness under a separate root `tools/` directory, not inside the reference. The harness can require the existing CommonJS geometry/catalog/physics exports without rewriting them. Node is a development-time oracle only, never an application dependency or JavaScript bridge.

Run `cd web && node --test` when Node is available. Existing coverage consists of 15 test cases: cube color mapping; face numbering/bevel geometry and seeded rolling for D8/D10/D12/D20; rail-top contacts, fast tunneling, inside corners, seeded cube settling, escape recovery, and perched recovery. The polyhedron trials cover counts 1 and 5; cube trials cover 1 through 5. These tests do not cover DOM transitions, history validation, sound, context loss or native lifecycle.

Inspect the runnable browser application separately for user-facing behavior. Record scenarios, initial state, actions and expected observations, including keyboard focus and renderer fallback. A development harness may supply a fake clock/storage or a seeded runtime before scripts load without editing source files. Treat observed behavior separately from source-derived expectations. No browser execution has yet been completed in this session.

### Shared fixture format

Store versioned JSON fixtures under `fixtures/`, with reference hash, generator/runtime version, case ID, numeric conventions, input and expected output. Define coordinates as right-handed reference coordinates, quaternion order x/y/z/w, and reference simulation time in integer ticks at 240 Hz; native scene time is recorded separately without assuming the same timestep. Preserve explicit face IDs, normals and labels.

Export categories incrementally:

1. Catalog: face normals/values, cube colors, polygon topology and valid ranges.
2. Scoring: poses facing every face upward, rotated poses and ties. Include input quaternion and expected face/value/alignment.
3. State scenarios: selection, roll, clear, completion; explicit expected phase, values, history and enabled controls.
4. History: modern and legacy arrays; invalid root JSON, unknown type, fractional/negative/out-of-range values, empty/oversized arrays, mixed valid/invalid records, more than six valid records, duplicates and storage failures.
5. Physics: launch states, intermediate poses/contact invariants, selected settled outcomes, escaped/perched/tilted/stray recovery scenarios, and the existing regression seeds.

Use the reference test LCG (`state = (1664525 * state + 1013904223) mod 2^32`, output `state / 2^32`) with Swift wrapping UInt32 arithmetic in the test adapter. Record whether a seed continues across trials: existing tests reuse the stream, not reset it per roll. Export a random tape or complete initial body state where random-consumption differences would otherwise obscure the test. Production uses a system random generator for launch/recovery inputs. Identical launch randomness does not make RealityKit outcomes identical to the reference or across OS versions.

### Comparison policy

| Behavior | Comparison and reason |
| --- | --- |
| Face/color identity, totals, history order, guards | Exact semantic equality |
| Catalog planes/normals and scoring math | Compare exported Double geometry at 1e-7 initially; document Float conversion tolerance separately, initially 1e-5 for unit normals |
| Native simulation | Physical invariants and completion criteria, not identical trajectories or face results from the JavaScript solver |
| Rail penetration | Reference bound is `gap >= -0.003 - 0.00001`; native tests need a separately agreed tolerance for native collision shapes/scale and checks against visible geometry |
| Settled faces | Preserve alignment >= 0.986 and legal values/containment; calibrate floor clearance to native geometry (reference polyhedron bound < 0.025) |
| Seeded settling corpus | Existing cube 15 simulated seconds, polyhedron 12 seconds; test bounds, not production timeouts |
| Rendering | Poses/labels agree with scorer, tray and airborne dice remain framed; visual review, not browser pixel snapshots |

Fix tolerance policy before investigating failures; do not loosen it simply to get green tests. Do not treat different native/reference final values as failures. Investigate containment, alignment, recovery, scoring and excessive duration separately; capture native scene poses and engine/OS versions for failures. Snapshot equality alone cannot establish physical correctness. Distribution checks can reveal gross bias but must not be advertised as proof of fairness or used as flaky unit tests.

### Swift and UI tests

Use Swift Testing with parameterized cases for each die/count, validation, scoring, state transitions and pure settlement/recovery policy. Keep these tests synchronous and independent of SwiftUI/RealityKit. Synthetic timed snapshots avoid wall-clock sleeps. Real collision and completion tests use a hosted RealityKit scene and asynchronous expectations with bounded timeouts; do not claim headless deterministic engine execution. Use an in-memory persistence substitute for corruption/failure/order tests. Inject deterministic completion into session tests; assert one completion/record even if cancellation or stale events arrive.

Use XCTest with XCUIAutomation for launch defaults, selection limits, rolling locks, result/history, clear-during-roll, duplicate identical rows, keyboard focus, system Reduce Motion presentation and lifecycle. Assert accessibility identifiers/values, not pixel positions. Real rendering/audio need simulator/device checks beyond unit tests.

Required edge cases: all six types at counts 1–5; repeated roll activation; count bounds; changing configuration after completion; clear while rolling; invalid stored entries interspersed with valid ones; disabled audio; renderer failure; suspend/resume with no catch-up; closing a rolling window; two windows finishing concurrently; clear versus pending completion/write; cancellation just before completion; resize without relaunch; typed outcomes disagreeing with configuration; nonsettling recovery without a fabricated score.

## 3. Phases and acceptance gates

### Phase 0 — Review and baseline (next, after approval)

Agree to the architecture decisions and minimum OS versions. Confirm RealityKit rendering/physics API availability and deployment requirements. Resolve the duplicate `.gitkeep` resource issue through target exclusion or another reviewed folder-tracking approach. Keep App folders out of unnecessary resource copying. Establish app/test schemes for iOS/iPadOS/macOS, and decide the scaffold target naming and unintended visionOS support. Provide Node in the development environment if permitted, without adding it to the native app.

Acceptance: native scaffold builds for the intended destinations; existing web tests actually run and pass; reference hashes are recorded; setup changes are narrowly scoped. A failure here is recorded and resolved before claiming a clean baseline.

Lesson: Xcode project versus target versus scheme; folders do not create Swift namespaces or assemblies. Compare a target to a .NET build artifact, not to every directory.

### Phase 1 — Characterize the reference and define values

Implement the external fixture exporter and domain enums/structs with validation. Add a Swift Testing target and bundle/read fixtures through the test target, not production resources. Establish face identity and history fixtures before physics work.

Acceptance: every face of every type scores correctly from known poses; illegal configurations/outcomes are rejected; D10 includes 10; colors never have totals; fixtures reproduce from the unchanged reference. No GPU is needed to run these tests.

Lesson: associated-value enums, exhaustive switch, optional values, Codable validation and value semantics versus C# reference-oriented collections.

### Phase 2 — SwiftUI interaction and session ownership

Build the native controls, current result and history presentation around `@MainActor @Observable RollSession`. Use a test-only deterministic scene-service substitute to exercise lifecycle; do not ship arbitrary picked results as the real product. Start with clear, accessible UI, not 3D polish.

Acceptance: default selection, bounds, rolling guards, selection reset and clear-during-roll work in tests; one completion yields one record; repeated identical records have distinct identity; resizing and large text remain usable. Demonstrate on compact and wide layouts.

Lesson: SwiftUI views describe UI values; they are not long-lived view controllers. Explain State ownership, Bindable editing, Observation invalidation and why a class is appropriate for shared session identity.

### Phase 3 — Native physics feasibility and one-die vertical slice

Build a hosted RealityView with static tray/floor/rails and one dynamic cube using RealityKit collision shapes and physical materials. Launch with supported impulses, read actual poses/motion, and feed pure Swift scoring/settlement rules. Validate camera and upward labels. Verify continuous collision detection and normal-speed simulation on iPhone, iPad and Mac.

Acceptance: a cube physically falls, rebounds and produces its actual upward face; each known orientation maps to the correct visible label; no preselected results. Demonstrate pause/resume on the target OS matrix and record what happens when scene presentation fails. Agree to native physical tolerances before expanding the feature. Skip animation and accelerated simulation are outside v1 scope.

Lesson: RealityKit's entity/component model, dynamic versus static bodies, collision geometry versus visible mesh, coordinate spaces, impulses and why engine sleep does not alone validate an outcome.

### Phase 4 — All dice and application-specific physical policies

Add convex collision shapes and labeled visual meshes for D8/D10/D12/D20 plus color dice. Implement pure Swift quiet, containment, upward-alignment and recovery decisions from scene snapshots; apply recovery operations through the scene adapter. Tune physical scale, gravity, friction and restitution against reference behavior without copying solver internals. Keep roll identity stable through asynchronous scene preparation and recovery.

Acceptance: all types/counts complete over a recorded launch corpus; rail-top, fast-body, corner, escape, perch and tilt scenarios satisfy the agreed native physical invariants. Only affected dice are recovered. Visible labels and scored values agree. Test normal-speed rolls; stale/canceled completions never append history. A diagnostic duration budget leads to retry/cancel, never fabricated scoring. The 12/15-second reference bounds are baseline observations; document any native replacement bounds before acceptance.

Lesson: testable policy versus framework mechanism, value snapshots, quaternion scoring, seeded launch inputs versus nondeterministic engine outcomes, async cancellation and scene subscription ownership.

### Phase 5 — Durable history and native lifecycle

Add the versioned Codable store, app-scoped shared history, independent window sessions and ordered load/append/clear. Pause/resume active simulations, cancel on window closure and persist completed records only. Do not build browser-storage import unless separately requested.

Acceptance: corruption and storage failure do not prevent rolls; newest six valid records survive relaunch; late loads/writes cannot resurrect cleared entries; concurrent window completions have a defined order; canceled rolls create no records. App termination restores history, not an unfinished throw.

Lesson: Codable is serialization, not business validation; ARC ownership, app versus scene lifetime, and why persistence choice should match six small records rather than imitate a server database architecture.

### Phase 6 — Audio, accessibility and platform behavior

Add native impact audio with material variation and throttling. Honor system Reduce Motion for decorative transitions and camera motion, review essential dice-motion presentation without acceleration, and provide accessible result announcements, named colors, large text, system appearance and focused keyboard commands. Keep audio interruption and platform-specific behavior isolated.

Acceptance: audio failures/interruption leave rolling functional; sound is off initially; no random-stream coupling; VoiceOver announces one result; controls remain usable at accessibility text sizes and narrow windows; keyboard commands do not hijack editing focus. Validate on physical devices where simulator behavior differs.

Lesson: environment-driven UI, localized presentation versus stable domain identity, lifecycle-aware resources, and native accessibility beyond a visual replica.

### Phase 7 — Integration and release readiness

Complete visual materials/labels and failure presentation. Run the characterization suite, native unit/UI suites and reference regression tests; verify reference hashes. Build/test on the agreed minimum and current OS matrix, with an iPhone, iPad and Mac coverage plan. Profile only after correctness is established and when measurements justify it.

Acceptance: the complete roll-to-history flow works on each platform; presentation-only failure retains textual results when physics remains available; scene-engine failure offers recovery without scoring; no scoring drift from graphics/audio; suspend/resume and window closure pass; all intentional deviations are documented. Record device evidence and any remaining limitations instead of claiming unperformed coverage.

Lesson: distinguish semantic correctness, visual quality and responsiveness; explain any measured optimization and its ownership/concurrency trade-offs.

## 4. Baseline progress — 7 December 2026

- Excluded `.gitkeep` files from app build inputs, resolving duplicate resource outputs while retaining folder tracking.
- Restricted supported platforms to iOS/iPadOS/macOS; removed visionOS from supported platforms and device families.
- Xcode BuildProject succeeded for My Mac (macOS 27.2 SDK), iPhone 17 Simulator and iPad (A16) Simulator (iOS 27.2 SDK). Restored My Mac as the active destination. These are compile/build checks, not runtime UI validation.
- Ran the unchanged reference suite using Node v24.23.0: 15 tests passed, zero failures. Used the official Darwin ARM64 binary in a temporary directory, verified against the official SHA-256 manifest; no global install or application dependency was added.
- Recorded SHA-256 hashes of all 12 reference files in `fixtures/reference-manifest.json`.
- Phase 1 has started: native value types and a Swift Testing target now exist; see the progress entry below.
- The current 27.2 deployment targets remain provisional development settings. Release minimum OS versions and RealityKit availability validation remain open; no older-OS support is claimed.

Next: define and test the small domain value types and reference scoring fixtures. No interactive browser run or native runtime/device checks have been performed. The app target is still named MyApp; cosmetic renaming is deferred.

## 5. First domain slice — 7 December 2026

Implemented `DieKind`, `DieColor`, `RollConfiguration`, `DieOutcome` and
`RollResult` in `native/App/Models/Dice.swift`. Throwing initializers reject
invalid counts, outcome counts, mismatched number/color outcomes and out-of-range
faces. Results preserve outcome order and derive totals; colors have no total.
Pure domain types explicitly opt out of the app's default MainActor isolation
and conform to Sendable for future snapshot boundaries.

The `RollRoomTests` scheme runs Swift Testing cases from `native/Tests/`.
All 52 parameterized cases passed on My Mac, and the app builds successfully.
The test target has no app host: `Tests/Dice.swift` is a relative symbolic link
to the production source, so the exact same implementation compiles into the
isolated test bundle without a new framework/package. This tests domain behavior,
not app-module wiring or UI integration. Preserve the link when checking out the
repository. Simulator test execution remains to be validated.

Remaining phase 1 work: external fixture export, catalog geometry and upward-face
scoring characterization. No physics or UI features have been implemented.

Repository checkpoint `d4d0080` contains the prior scaffold and architecture.
The assistant could not access GitHub HTTPS credentials; the user subsequently
confirmed that pushing this checkpoint through Xcode succeeded. Subsequent domain work is not part of that commit.

## 6. Face scoring characterization — 7 December 2026

Added `tools/export-dice-reference.cjs`, which verifies the reference manifest,
exports `fixtures/dice-scoring.json`, and generates the native face catalog.
The generated constants preserve original normals, labels and face order for all
six die types. No JavaScript or fixture loading is used in the shipping app.

`FaceScoring` uses Apple's simd quaternion rotation to read the upward face and
alignment. It normalizes finite nonzero quaternions, rejects invalid ones and
exposes the reference 0.986 alignment threshold without claiming that orientation
alone means a roll has settled. The numerical scorer uses Double precision;
conversion from RealityKit's Float poses belongs at the scene boundary.

Validation: all 64 native test cases pass on My Mac and iPhone 17 Simulator,
including comparison of 254 reference poses (every face plus 192 seeded rotations).
Coverage includes catalog ranges/unit normals, orientation scale/sign invariance,
invalid quaternions and tilted poses. The exporter check passes and all 15 web
regressions pass; reference hashes remain unchanged.

Phase 1 is still in progress: history-decoding fixtures and the later native mesh
geometry are not implemented. The UI remains the starter screen. Geometry for
rendering/collision will be addressed in the RealityKit vertical slice; current
catalog data describes scored face normals and outcomes only.

## 7. History characterization — 7 December 2026

Added a pure `HistoryDecoder` that converts the supported reference history
representation into validated RollResult values. Legacy arrays become D6 rolls;
invalid entries are discarded before retaining six results. Duplicate results
and input order are preserved. Missing/malformed data yields an empty history.

The external exporter evaluates the unchanged reference loader source against
23 scenarios and checks all reference hashes first. Tests cover those outputs
plus malformed-document rejection, invalid value types, duplicates and filtering
order. The decoder uses Decodable parsing with domain validation; it does not
read storage, allocate history IDs, or introduce browser import functionality.
Native versioned persistence and stable record identity remain in phase 5.

Validation: 69 native cases pass on Mac and iPhone 17 Simulator; both app builds
pass. Both fixture export checks pass and the web reference remains unchanged.
The domain/characterization portion of phase 1 is now ready for the SwiftUI
session milestone. Full native mesh geometry remains in phase 3, and runtime
browser observations remain separate from this source-based characterization.

Next: phase 2, observable session state and native controls, using a deterministic
simulation substitute only in tests/previews until RealityKit is connected.

## 8. SwiftUI session milestone — in progress

Native controls/result/history views and MainActor Observation session state are
implemented. Each window owns its selection/phase; history is shared in memory.
Selection guards, cancellation, stale completion rejection, exactly-once recording,
clear-during-roll, six-entry ordering and duplicate row IDs have unit tests.
The production Roll action remains disabled until a real simulation driver is
connected. Interactive deterministic data exists only in a clearly named preview.
The tray is a staged placeholder, not a physics scene. Persistence/audio are not
implemented. Ready-state previews were inspected on Mac and iPhone; runtime
interaction/accessibility validation remains outstanding.

## 9. Approved interactive-device milestone

After the standard RealityKit vertical slice, add a separate mode where the phone
is a closed box with a screen floor, edge walls and an invisible lid. Core Motion
gravity drives tilt and user acceleration drives shaking. Preserve standard mode
for Mac and devices without suitable sensors. The user approved continuous motion with recording only after returning face-up
and settling, with meaningful motion required to re-arm. Do not extend standard-mode
recovery rules to this mode.

Acceptance to design before coding: face-up/landscape axis transforms; tilt to all
four walls; upward bounce and lid containment; repeated shaking; pause/resume and
missing motion data; no duplicate result while stationary; clean mode cancellation.
Use deterministic motion traces for mapping tests and real iPhone/iPad hardware
for physical feel. Do not replace RealityKit with a custom physics solver.

## 10. Standard D6 physics slice — 8 December 2026

Connected the production Roll action to a non-AR RealityView and RealityKit rigid
bodies for D6 counts 1–5. Other die types remain selectable but cannot roll yet;
the UI explains their pending availability. Visible face pips use the same catalog
normals and values as scoring. The floor and four rails are static bodies; dice
are dynamic bodies launched with linear/angular impulses and continuous collision
detection enabled. No results are preselected. History remains in memory.

The first meter-scale prototype uses 0.12 m cubes in a 1.2 m interior tray.
Settlement requires speed below 0.015 m/s, angular speed below 0.08 rad/s,
upward alignment at least 0.986, center within the interior, and center height
within 0.006 m of half the cube side. Every die must satisfy these conditions
with unchanged outcomes for 0.5 seconds. These initial tolerances were selected
before runtime trials; they are prototype acceptance values, not tuned parity
claims. Samples separated by more than 0.15 seconds reset the quiet window.
A 15-second budget cancels with a retry message, never invents a score.
Automatic recovery for stacks/perches and other polyhedra remains phase 4.

Current lifecycle intentionally cancels and freezes an unfinished roll on scene
inactivation/disappearance, recording nothing. This is a temporary vertical-slice
limitation: the planned pause/resume policy still requires implementation and
validation. Completed bodies freeze to keep the visible result stable. The
rounded visual cube uses a box collider; bevel-matched collision geometry is
future refinement. A static preview does not establish physics execution.

Swift lesson: RealityKit entities have reference identity and components for
rendering, collision and physical behavior. The scene owner lives on MainActor;
its high-frequency transforms do not pass through Observation. Immutable Sendable
snapshots cross into pure settlement logic, similar to passing DTO values from
an engine adapter into a domain rule, while Swift structs retain value semantics.
SwiftUI's cancellable task samples the scene and stops with view lifetime.

Validation: 81 Swift Testing cases pass on Mac and iPhone 17 Simulator. App
builds pass on Mac, iPhone 17 and iPad (A16) Simulator. On the live iPhone
simulator, 2D6 scored 3+3, 1D6 scored 1, and a 5D6 retry scored 1+1+1+1+6;
visible upward pips matched each recorded result. Rolling disabled controls and
completion retained history. The first 5D6 attempt stayed clustered/perched and
correctly timed out without a result, demonstrating the need for phase 4 recovery.
Selection changes now clear stale dice and the retry message. This is a small
runtime smoke check, not a launch corpus or fairness claim. Mac/iPad runtime,
all six known visual orientations, lifecycle, and physics stress checks remain
open; phase 3's full acceptance gate is not yet complete. All 12 original web
reference file hashes were verified unchanged.

## 11. Visual material and lighting pass — 8 December 2026

Implemented wood/felt PBR tray, brass inlay, rounded ivory D6 mesh with 21 actual
pip recesses, warm key shadows, cooler fill and studio environment reflections.
Reorganized the native UI around the tray, controls and result/history panels.
Ready-state dice represent the selected D6 count and are unscored display objects.

Validation: 83 tests pass on Mac and iPhone Simulator, including mesh bounds,
finite unit normals, triangle winding/nondegeneracy and every face's pip count
and recess depth. App builds pass on Mac and iPad Simulator; the live iPhone build
was installed and inspected. iPhone framing and control placement are readable;
a 2D6 roll completed with visible 2+1 matching total 3. Another apparently flat
roll timed out before that retry, so settlement reliability remains an open
physics issue. Simulator visual evidence is not a physical-device performance
measurement. The device interaction tool does not offer Mac interaction in this
workspace; Mac build/preview checks do not imply live Mac interaction coverage.

Rendering remains real-time RealityKit PBR, not full ray tracing. The final art
pass still needs physical-device assessment and wider accessibility/appearance
coverage. The standard-mode recovery milestone and interactive motion mode are
unchanged by this visual work. The web reference has not been edited.

## 12. Prompt feedback for stopped dice — 8 December 2026

Replaced the 15-second-only invalid-roll wait with a separate stillness detector.
If the entire roll stays within 1 mm and approximately 1 degree of its anchor
poses for 0.8 seconds without yielding a valid result, freeze and offer retry.
Compare with the start of the window rather than the previous frame so slow
cumulative motion resets the window. Missing observations, long sampling gaps,
changed dice counts or invalid poses cannot build a stillness window. This uses
actual transforms independently of velocity readings; it never converts an
invalid pose into a score. Valid outcomes still require the existing 0.5-second
quiet/alignment/containment checks. The overall fallback is now 8 seconds.

86 unit tests pass on Mac and iPhone Simulator; app builds pass on both. New
coverage includes a perched die prompting retry within one second, slow sliding
and rotation, and interrupted observations. Automatic physical recovery remains
separate work. This supersedes the earlier 15-second prototype timeout.

### Subtle bounce tuning

At the user's request, reduced D6 restitution from 0.35 to 0.25 and tray
restitution from 0.25 to 0.18 for a slightly cushioned rebound. Gravity, friction,
launch impulses and result validation remain unchanged. Restitution controls
collision rebound; lowering gravity instead would alter the whole fall and risk
a floaty feel. This is a first feel adjustment, not a measured real-material fit.

Live verification: three timeout-fix 2D6 throws completed with matching visible
faces; no invalid-rest condition occurred in that small sample. After reinstalling
the bounce adjustment, a 2D6 throw completed by the four-second capture with 1+2
matching total 3. Screenshots do not measure rebound height or subjective feel.
The latest app also built successfully for Mac and the installed iPhone simulator.

## 13. Continuous box and reference-inspired throw — 8 December 2026

Replaced the four visible rounded wall blocks with one continuous closed frame
mesh and one continuous brass inlay. Simple invisible wall colliders remain;
there are no overlapping visible end caps. Rounded visual inner corners differ
slightly from the square collider corners (12 mm corner radius).

After user feedback that the softer rebound lost the JavaScript version's fun,
read the original launch and contact code without modifying it. Reference dice
are 1.04 units wide, with gravity 18, sideways launch 4–6.6, height 1.45–2.2 and
spin up to 14 rad/s. Native launch lengths/velocities and gravity now use scale
0.12/1.04, preserving the reference's time proportions. This sets native gravity
to about 2.08 m/s². Launch is across the tray with random uniform orientations,
not an upward impulse from fixed-axis poses. Angular impulse uses the cube's
mass moment of inertia to request the reference spin range.

Restitution inputs are now 0.29 felt, 0.43 wood, 0.46 dice, informed by the original
contacts; native friction is 0.55. RealityKit combines material pairs and solves
contacts differently, so these are feel inputs, not a claim of identical physical
trajectories. The eight-second safety budget and early invalid-rest feedback are
preserved. This supersedes the prior 'gravity unchanged / softer rebound' tuning.

Validation: 86 unit tests pass on Mac and iPhone Simulator; Mac app build passes.
iPhone runtime inspection shows a closed continuous rim without corner gaps.

### Sliding correction after user feedback

The user reported excessive sliding with the reference-scaled gravity. Raised
native gravity from 2.08 to 6.5 m/s², felt friction from 0.55 to 0.9 and dice friction
from 0.55 to 0.8. Retained the across-tray launch, spin and restitution settings.
Lower gravity reduced contact loading and was a poor feel match in this solver;
scaling reference constants alone is not sufficient to reproduce its damping.
This replaces the preceding gravity/friction tuning. Mac build passes; live
checks are being repeated against these updated values.

Updated iPhone runtime check: both 2D6 (1+5=6) and 5D6 (1+5+5+4+6=21)
completed by the three-second capture with matching visible faces. Neither showed
prolonged sliding or a timeout in this two-roll sample. Latest iPhone build and
installation passed. The prior 86-test suite passed before the coefficient-only
correction; domain and settlement logic were unchanged by that correction.

## 14. Interactive device mode: first working slice — 8 December 2026

Pushed the reviewed classic-tray checkpoint as `bdab560` to
`origin/migration/native-swiftui` before starting this work. Subsequent interactive
changes are local for review and device validation.

Added a capability-gated Classic/Interactive switch on iPhone/iPad. Standard mode
remains the default and the only mode on Mac and devices without device motion.
Core Motion uses the current SDK's view-relative `deviceMotionBody` API via a
small UIKit adapter, avoiding guessed hardware-orientation transforms. Motion is
polled from a view-lifetime task; updates stop on inactivity or disappearance.
Added the motion-usage description through the Xcode build-setting tool.

Interactive mode uses a top-down camera, dynamic dice, tilted scene gravity,
filtered/capped opposite acceleration from shaking, and an invisible lid at
0.4 m with upper wall colliders. Floor/wall/lid resting poses are valid simulation
states; scoring runs only when the device is face-up and still. Meaningful tilt,
rotation or shake arms a new session request. A completed result stores its gravity
baseline so a still box cannot repeatedly append history. Mode changes cancel
pending results, clear the current presentation, and retain selections/history.
Stale/missing motion freezes and cancels without scoring; fresh samples restart
the sensor policy. There is no eight-second timeout while deliberately shaking.
A face-up but unscorable quiet result prompts another shake.

The first slice keeps the existing tray region and selection/history layout; the
final screen-edge container/full-screen interaction is not yet implemented.
Rotational inertial forces, physical-device response tuning, corner/lid stress
verification, and the behavior of view-relative motion across supported hardware
remain device-validation work. No simulator-only sensor substitute ships in the
app. Existing provisional 27.2 deployment targets permit the new body-relative API;
older-OS support remains undecided. Only D6 is currently enabled, as in classic mode.

Tests cover all six gravity directions, shake sign and bounds, face-up/still
requirements, meaningful movement/re-arming, stationary duplicate suppression,
invalid/out-of-order samples and stale-filter resets. Mac/iPhone/iPad builds pass.
The final suite passes all 94 tests on both Mac and iPhone Simulator. A simulator
interaction check confirmed Classic remains available and a 2D6 roll completed
with visible faces matching its recorded total. `git diff --check` also passes.
Sensor response, physical feel and rotated-screen behavior require a real iPhone
or iPad; these cannot be established by simulator policy tests.

Swift lesson: `DeviceMotionPolicy` is a mutating struct that owns its small filter
state; each copy has independent state. The MainActor sensor adapter has reference
identity and owns the hardware manager. Passing Sendable snapshots keeps Core
Motion objects out of the testable model, similar to a narrow adapter boundary in
.NET, without introducing a service hierarchy or dependency-injection container.

## 15. Full-screen box and finger interaction — 8 December 2026

Interactive mode now automatically fills the display in portrait and landscape.
The wood rim follows the screen edges, while dice retain their physical size.
Controls and system bars are hidden by default. Tap the tray to reveal Exit,
dice count, history and status; tap again to hide them. A device first held upright
or face-down displays a placement hint until it has been laid face-up once.

Swiping through a die applies a directional impulse proportional to finger speed,
with bounded strength and a small lift. Off-center contact adds spin. A drag hits
each crossed die at most once; it does not push every die in the box. Touch
coordinates use the measured RealityView frame so safe-area offsets do not shift
the apparent contact point. The phone's sensor still determines gravity and gates
scoring. A finger push starts a normal pending roll, never an invented result.

Classic and Interactive preserve one RealityView to avoid replacing the renderer
on mode transitions. Rotation resets an in-flight throw and the motion baseline
without removing history. Opening history suspends sampling until dismissal;
backgrounding also suspends it.

Validation: 103 tests pass on both Mac and iPhone Simulator. App builds pass for
both destinations. Device-interaction checks confirmed immediate tray rendering,
automatic portrait/landscape filling, tap reveal/hide, count changes, history,
Exit, and a subsequent Classic roll. Portrait upward and landscape rightward
swipes moved only the crossed die and kept the interface hidden. Simulator
verification used the DEBUG-only layout flag, with no synthetic sensor data.
Actual motion feel, gravity-driven placement hint presentation, scoring under
real motion, and lid/corner stress still require a physical iPhone or iPad.

Swift lesson: SwiftUI view identity governs the lifetime of a hosted renderer;
changing its layout can preserve identity, while replacing branches may recreate
it. Pure structs (`TrayViewport`, `FlatPlacementHint`) and the `FingerPush` math
separate testable calculations from MainActor-owned RealityKit entities. Gesture
impulses change momentum; the physics engine owns subsequent movement.

## 16. Pre-device polish — 8 December 2026

Added short opacity transitions for the Interactive controls and a smaller,
rounded placement hint. Reduce Motion disables these transitions. A light
SwiftUI sensory-feedback impact (0.45 intensity) triggers only when this window's
session moves from rolling to completed, in either mode. Hardware support and
the felt strength of feedback still require physical-device validation.

Wood UV coordinates now follow measured surface distance, with whole repeats
closing the ring seam; rounded corners no longer receive the same amount of
grain as long straight rails. Resizing recalculates the wood mapping and scales
both felt color and normal texture coordinates together, keeping texture density
approximately consistent rather than stretching the original square textures.
The texture initializer also uses the current, nondeprecated RealityKit API.

## 17. Interactive vertical inertia tuning

Physical-device feedback identified weak lift when the phone reverses from an
upward movement to a downward movement. Screen-normal acceleration now uses a
15 ms smoothing time constant instead of 60 ms, and a 9.81 × 1.15 conversion
from g to scene acceleration. Lateral response remains at 6.5 with 60 ms
smoothing; gravity, friction, restitution, and box dimensions are unchanged.
This deliberate assist preserves brief reversals and gives vertical shaking
more lift without making stationary dice slide.

Impulses now integrate the accepted sensor sample interval instead of the render
interval, with a 50 ms cap and a 20 ms reset interval after sensor gaps longer
than 250 ms. The existing 3 g input bound remains in place. Tests cover a
lift/reversal/landing trajectory using a simple one-dimensional floor model,
small hand tremors, extreme vertical acceleration, and sensor timing. All 107
tests pass on Mac and the iPhone app builds. Actual airborne feel and full
RealityKit contact behavior still need another physical-device test.

## 18. Larger dice and more energetic interactive shakes

Following another physical-device test, D6 side length increases from 0.12 to
0.18 m in both modes. Mesh vertices scale uniformly, preserving bevel and pip
proportions; collision shapes, floor settlement height, finger contact range,
and resting spacing follow the new size. Classic roll launch speed is preserved
while spawn spacing is adjusted for the larger cubes.

Interactive ceiling clearance doubles from 0.4 to 0.8 m above the felt, and
invisible side extensions reach the new lid without gaps. Vertical shake assist
increases from 1.15× to 2.4× Earth acceleration. Lateral shake gain ramps from 1×
to 1.6× between 0.2 g and 1 g; tilt gravity and contact friction remain unchanged.
The trajectory regression now includes ceiling contact. All 107 tests pass and
the iPhone app builds; subjective feel still needs physical-device validation.


## 19. Remaining die types

Colors, D8, D10, D12, and D20 now render and roll in Classic and Interactive
modes. Interactive mode preserves the selected type, and its overlay menu offers
the same six choices as Classic. Counts remain homogeneous and limited to 1–5.
D10 outcomes remain 1–10; color results have named swatches and no total.

`tools/export-dice-shapes.cjs` reads the untouched web reference and emits static
Swift geometry in `DieShapeCatalog.swift`. It preserves the reference face order,
labels, normals, bevel planes, and proportions, removing duplicate/collinear
bevel vertices. There is no JavaScript runtime or bridge in the app. All rendering,
collision detection, and dynamics use RealityKit. Native text meshes mark the
polyhedral faces; 6 and 9 have underlines. Colors uses the rounded cube mesh with
six colored surfaces and no recessed pips.

Scene preparation builds reusable templates with beveled convex collision hulls
for the polyhedra. Cloning a template shares mesh resources while giving each die
its own entity transform and physics body. The existing settlement tracker now
uses the selected kind and transformed hull vertices to require floor contact,
tray containment, low velocity, and a sufficiently upward-facing labeled face.
A bevel-balanced or airborne die never receives a fabricated result. The cube
continues to use its existing box collider and recessed-pip artwork. Classic
launches use separated grid slots to avoid overlap with five larger dice.

Tests cover every face of every kind at its actual resting height, airborne
rejection, complete-roll settlement, hull convexity/winding, reference face labels,
and six solid color faces. Physical motion feel still requires a real device;
simulator testing cannot validate Core Motion input.

Validation: all 118 tests pass on Mac; the iPhone app builds. iPhone 17 simulator
checks confirmed visible results for Colors (Red/Blue), D8 (3+5), D10 (3+6),
D12 (10+7), D20 (5+16), and five D20 (15+11+16+20+1). Interactive type changes,
finger pushes, hidden overlays, and landscape filling also passed. A five-D20
retry was diagnosed as a die leaning against its neighbor (alignment 0.98047,
zero velocity, floor contact), correctly below the 0.986 face-up threshold.
Temporary diagnostics were removed. Xcode is restored to MyApp / iPhone.

## 20. iPhone-first release; D20 deferred

The first release targets the iPhone device family and iOS platforms only.
The Mac and iPad source remains available for a later release; the independent
unit-test target still supports Mac. App Store Connect's availability choices
for running the iOS app on Apple silicon Macs must be set separately at submission.

Simulator captures reproduced isolated D20 bodies sleeping with face alignments
of 0.96338 and 0.94290, zero velocities, and floor contact. Scoring correctly
rejects those poses. Polyhedral colliders now use the underlying numbered-face
hull; visual meshes retain their bevels. This alone did not resolve D20 sleeping.
An experimental automatic recovery nudge was rejected for its visible hop and
has been removed. The original quiet-window and retry behavior remains.

D20 is excluded from both Classic and Interactive selectors and template loading
for this release. D6, Colors, D8, D10, and D12 remain available. The D20 domain
model, geometry, and characterization tests remain for future work. Both menus
share `DieKind.availableCases`, keeping release availability in one place.
[GitHub issue #7](https://github.com/Macromullet/die-roller/issues/7) records
reproduction details, captured poses, and acceptance criteria for restoring D20
without visible correction hops or fabricated results.

Validation: all 124 unit tests pass, including release availability, captured
invalid D20 pose rejection, and numbered collision support planes.
