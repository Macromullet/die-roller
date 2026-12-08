# Roll Room: characterization and phased migration

Status: architecture reviewed and continuation authorized, 7 December 2026. Baseline setup has begun; the native app remains the starter screen. V1 uses RealityKit physics and omits Skip animation.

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
