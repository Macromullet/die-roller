# Roll Room: proposed native architecture

Status: reviewed architecture, continuation authorized on 7 December 2026. Baseline setup is underway. Learning idiomatic Swift and Apple development takes priority over a literal port. The JavaScript application remains unchanged as the behavioral reference.

V1 scope decision: omit the Skip animation control and accelerated simulation. Rolls run at normal simulation speed. References to skip behavior in section 2 describe the web application only. System Reduce Motion remains a separate accessibility consideration.

## 1. Evidence and scope

This analysis reads `web/index.html`, `styles.css`, all eight JavaScript modules, and both existing test files. Behavior below is established by source inspection, not by a completed interactive browser run. The original developer primers remain useful supporting context.

| Source | Responsibility |
| --- | --- |
| `web/js/app.js` | DOM composition, selections, roll lifecycle, frame scheduling, history validation/storage, sound synthesis |
| `geometry.js` | Vector/quaternion operations, rounded cube and tray geometry, face and pip mappings |
| `dice-catalog.js` | Dice types, convex hull construction, face numbering, bevel geometry, color identity |
| `physics.js` | Launch randomness, fixed-step integration, collision response, recovery, settling, upward-face scoring |
| `camera.js` | Perspective projection and tray-centered framing that includes airborne dice |
| `ray-tracer.js`, `shaders.js` | WebGL rendering, procedural materials and labels, progressive samples, adaptive resolution |
| `canvas-renderer.js` | Projected polygon fallback using the same physical poses and face mappings |
| `index.html`, `styles.css` | Accessible controls/results, responsive layout, light/dark presentation |

The reference uses script-order dependencies and a shared `RollRoom` namespace. Geometry, catalog, and physics also export CommonJS modules for Node tests. The application is a closure containing mutable variables; `rollState === null` is effectively its idle state. DOM text and flags are derived manually. There is no server, network business dependency, account system, or mixed-die roll.

Current native code is only a SwiftUI Hello World entry point and screen. Existing folder names are organizational boundaries, not implemented modules. The application target is still named `MyApp` within `RollRoom.xcodeproj`; its configuration now targets iOS/iPadOS/macOS with provisional 27.2 deployment targets. Those are scaffold settings, not an agreed product support policy.

## 2. Features and behavioral contracts

### Selection and results

- Default: two D6 dice, sound off, skip animation unchecked, staged tray with no scored result.
- Select one homogeneous type: D6, Colors, D8, D10, D12, D20. Quantity is clamped to 1–5.
- A result comes from the settled orientation of each simulated die, in array order. Numbers are never selected before the throw.
- Numbered dice use 1 through their side count; D10 means 1–10, not 0–9. D6 uses pips, other numbered dice use numerals. Numbered totals are sums. Colors have named swatches and no numeric total.
- Cube local directions `+X,+Y,+Z,-X,-Y,-Z` map to numeric faces `3,1,2,4,6,5` and colors Orange, Pink, Yellow, Blue, Green, Red respectively. Their reference hex values are `#ff7a00`, `#ff2aa3`, `#f5c400`, `#0057ff`, `#00b341`, `#cc0000`.
- Polyhedron face labels depend on generated hull face order. Preserve exported normals and labels; do not rely on a different hull algorithm enumerating faces identically. Bevel faces are visual geometry, not additional scored outcomes.

### Application transitions

| Current state / event | Observed behavior |
| --- | --- |
| Ready or completed / Roll | Launch selected count/type; clear current result; show waiting message; enter rolling |
| Rolling / Roll again | Ignore; no queued throw |
| Ready or completed / change selection | Stage new dice; clear current result; retain history |
| Rolling / change type or count | Disabled in UI and guarded in handlers |
| Rolling / physics finishes | Read faces; publish result; prepend exactly one history entry; keep newest six; unlock controls |
| Any / Clear history | Remove history and attempt save; leave current result and active roll alone |
| Rolling / Clear then finish | Old entries disappear; finishing roll becomes the new first entry |
| Any / sound or skip toggle | Allowed, including during a roll |
| Any / resize | Reframe and redraw; do not relaunch, score, or append history |
| Rendering context loss | Switch to fallback; same simulation and result lifecycle continue |

The web roll button uses `aria-disabled` plus a handler guard rather than HTML `disabled`. Preserve the guard, not that DOM mechanism. Space rolls only without modifiers/repeat and outside interactive/editable controls. Native shortcuts must respect focus equivalently.

### Simulation and edge cases

`createPhysics` already injects its random source and impact callback. Each body stores position, quaternion, linear/angular velocity, derived axes, optional shape, and rim dwell time. A throw stores bodies and a shared quiet duration. Cube and convex-polyhedron contacts follow different geometry paths. All dice in one throw share a shape; mixed cube/polyhedron interaction is not an advertised capability.

- Integration uses `DT = 1/240` second, gravity 18, damping, contact impulses and friction. Quaternion normalization occurs during integration. Collision handling includes conservative rail motion to resist tunneling; replacing it with position clamping would change behavior.
- Normal animation accumulates elapsed time capped at 0.067 seconds per display callback. Skip animation adds 0.22 simulated seconds per callback, suppresses moving-tray rendering and impact sound, and still runs the same steps and scoring rules. It is accelerated simulation, not an instantaneous random answer.
- Quiet requires every squared linear speed below 0.010 and squared angular speed below 0.030. Completion requires at least 0.25 seconds quiet, no rim dwell, all centers inside the tray, and every winning face alignment at least 0.986.
- Quiet but tilted dice receive a fresh impulse after 0.5 seconds quiet; they are not scored on edges. The top-face helper itself breaks exact ties by first face index, but completion rejects materially tilted orientations.
- A die fully beyond the outer rail, below y = -0.48, or perched for more than 0.26 seconds is replaced with a new launch at a candidate location maximizing clearance. Only that die is recovered; its type is retained and quiet time resets. Slow strays outside the inner tray are also recovered before scoring.
- No production maximum duration exists. The 12/15-second limits in regression tests are test bounds, not automatic completion rules. Pathological nonsettling must not be “fixed” by inventing a score.
- Display and audio must not consume the simulation random stream. The web injects physics randomness independently; default global randomness is also used by audio, so an unseeded browser run is not a reproducible replay.

### History, sound, and rendering

History uses `roll-room.history.v1` in local storage. Legacy arrays are interpreted as D6 entries; modern entries contain `type` and `values`. Unknown types, empty arrays, more than five values, nonintegers, and out-of-range faces are rejected. Color storage uses indices 0–5. Filtering precedes keeping six entries, and order is preserved. Parse/access failures yield empty in-memory history; write failure does not prevent a roll. Selection, current result, sound and motion preferences are not persisted. Reload stages two D6 dice even if history exists.

Sound is optional synthesized impact feedback, differentiated by felt/wood/dice, speed-dependent, globally throttled to one event per 0.043 seconds. It starts off; unsupported audio hides the control, and initialization/resume failure turns sound off. Exact waveform and random pitch are presentation details, not scoring contracts.

Rendering has three capability levels: ray-traced (12 stationary samples), compatibility polygons (one sample), and results only if no 2D context exists. WebGL initialization failure or context loss falls back. Rendering consumes poses; it does not decide outcomes. Camera framing includes the tray and airborne dice. Preserve readable faces, visible containment and independence of scoring; pixel parity, progressive sample count, CSS breakpoints and WebGL diagnostics are not native requirements.

## 3. Recommended Swift design

Use one application target initially, shared by iOS, iPadOS and macOS. No WebView, JavaScript runtime, service locator, generic repository layer, or third-party package. Add a Swift package only if independent reuse or build boundaries warrant it later.

| Folder / proposed type | Responsibility and ownership |
| --- | --- |
| `Models/DieKind`, `DieColor`, `DieDefinition` | Stable identity, legal faces, immutable normals/geometry; no UI colors or localized strings as identity |
| `Models/RollConfiguration`, `RollResult`, `RollRecord` | Validated value types; configuration captured at launch; ordered typed outcomes; derived optional total |
| `Models/RollPhase` | Associated-value enum: ready, rolling with roll ID/configuration, completed with result; optional explicit recoverable failure case |
| `Models/BodySnapshot`, `SettlementPolicy` | Value-semantic poses/velocities and pure scoring, quiet/recovery decisions; no custom collision solver |
| `Services/RollSession` | `@MainActor @Observable` reference model owning UI-facing selection, phase, sound control, commands and roll lifecycle |
| `Platform/PhysicsScene` | RealityKit entities, dynamic bodies, collision shapes, launch/recovery operations and scene update subscriptions |
| `Services/HistoryStore` | App-scoped observable history owner with ordered load/append/clear operations and small versioned Codable persistence |
| `Views/` | Roll screen, controls, result and history; narrow data inputs and explicit actions |
| `Platform/TrayScene`, `ImpactAudio` | RealityKit presentation and AVFoundation audio, plus platform-specific lifecycle/command adapters |

These are a target shape, not an instruction to create all files in advance. Begin with the domain and add each concrete collaborator when exercised by a feature. Use injectable launch values, simulation-time snapshots and persistence operations for tests; a protocol is justified only for a real substitution boundary.

### Values, identity, and invalid states

Use enums for die kinds and color identities, structs for configurations/results/physical state, `let` for immutable definitions, and validated initializers for external data. Represent numeric versus color outcomes with associated values so colors cannot accidentally be summed. Validate that outcomes match the captured die kind and count; an enum alone does not establish that relationship. Make total a computed optional value rather than stored duplicate state.

Swift enums with associated values are closer to discriminated unions than ordinary C# enums: switching over a phase forces consideration of its payload. Swift structs, including arrays with copy-on-write storage, support independent logical snapshots; a Swift `Array` is not a shared mutable C# `List<T>`. Give history records stable IDs because repeated identical rolls are distinct list rows. Separate die identity from body storage so recovering a die does not change its result order or UI identity.

Use SIMD vectors and quaternions in value snapshots, matching RealityKit Float precision at the scene boundary. Fixture decoding may retain Double precision for reference comparisons. Convert explicitly and test orientation conventions. Native engine trajectories are not expected to match JavaScript numerically.

### Observation and ownership

A window root owns its `RollSession` through `@State private var`; children read that observable reference, use `@Bindable` for appropriate editable properties, or receive value inputs and actions. Guard selection mutations in session commands as well as disabling controls. Do not expose arbitrary mutation that bypasses phase invariants.

Unlike `INotifyPropertyChanged` subscription boilerplate, Observation tracks observable properties read by a view. It does not provide thread safety. Keep UI state on the main actor and avoid publishing every 240 Hz physics mutation through the observable model. The RealityKit scene owns high-frequency physical transforms and sends snapshots to pure settlement/scoring functions; result/history views observe low-frequency semantic changes.

Proposed window policy: each window has independent selection, tray and active roll; one app-scoped history store provides the shared last six completed rolls. Completion order determines shared ordering. This improves on independent browser tabs that overwrite local storage without reconciliation. The lifecycle and concurrency tests must explicitly cover this intentional change.

### Concurrency and lifetime

RealityKit owns integration, collision response and scene entities. Keep scene coordination on its required isolation context (initially MainActor), with small per-update sampling of at most five bodies. Pure scoring and settlement functions consume value snapshots, so most business tests do not require a scene. Do not create a simulation actor or detached task around framework entities merely to imitate a background game loop.

Use structured async operations for asset/shape preparation where supported, with view-lifetime tasks and cancellation. Explicitly cancel retained scene subscriptions when a scene closes. An `await` is a suspension point, not a promise of background execution. The project defaults to MainActor isolation; any genuinely heavy pure computation should have an explicitly reviewed execution boundary. No task per physics body or frame is needed.

`Sendable` snapshots contain values, not live RealityKit entities or mutable model references. Check a roll ID/generation after async preparation and before completion; reject canceled/obsolete output and append history once. Swift uses ARC rather than a tracing GC: a scene coordinator retaining an event subscription whose callback captures it can create a lifetime cycle. Use deliberate cancellation and capture ownership.

Proposed lifecycle: pause simulation/audio while inactive and retain in-memory state; resume without accumulating wall-clock catch-up. Closing a window cancels its unfinished roll and records nothing. Process termination restores history only. Background execution is unnecessary. A bounded simulation-duration diagnostic budget should surface retry/cancel on nonsettling; it must never generate a fictitious result. Its threshold is a review/spike decision, not an existing reference contract.

### Physics and rendering decision

Use RealityKit for both native 3D rendering and rigid-body physics, following the user's preference for Apple physics libraries. SwiftUI hosts the scene through RealityView. Dynamic dice use PhysicsBodyComponent and CollisionComponent; the tray/floor/rails are static bodies. Use appropriate convex collision shapes for polyhedral dice and a rounded-cube approximation tested against the visible mesh. Enable and validate continuous collision detection for fast dice. Use physical materials for friction/restitution, and supported impulses for launching/recovery. Do not continuously overwrite dynamic-body transforms or velocities to fight the solver.

Keep only application-specific policy in Swift: legal dice, randomized launch inputs, upward-face scoring, quiet detection, recovery of escaped/perched/tilted dice, history and command state. PhysicsMotionComponent provides motion observations; confirm supported initialization/impulse APIs in the spike rather than assuming arbitrary writes control dynamic bodies. Use one defined simulation coordinate space for poses, normals and velocities.

This deliberately replaces the custom JavaScript collision solver. Preserve business behavior and meaningful physical invariants, not 240 Hz integration, identical contact impulses, identical seeded outcomes, or exact reference trajectories. Engine sleep alone is insufficient to declare a valid result: still validate containment, alignment and quiet duration. Geometry approximations and physical scale require calibration before adopting reference numeric thresholds unchanged.

V1 uses normal-speed RealityKit simulation; there is no Skip animation control, fast-forward mode or acceleration feasibility requirement. Validate scene pause/resume for app lifecycle independently. PhysicsSimulationComponent gravity and solver settings remain available for physical tuning. Any future accelerated-roll feature requires a separate proposal.

Trade-off: substantially less custom numerical code and more native framework learning, but integration tests require a live RealityKit scene and outcomes may vary with engine/OS versions. Keep scoring/recovery policies independently testable using synthetic snapshots. A rendering error cannot be assumed independent of physics when both use the same engine: an active scene may allow textual results, but a scene-engine failure must produce a recoverable failure with no fabricated result.

SpriteKit is a 2D physics option and does not fit polyhedral 3D dice. Direct Metal concerns rendering, not a replacement first-party rigid-body solver. No custom solver or second physics engine is planned.

### Persistence and audio

For six small records, use versioned Codable data in UserDefaults behind the concrete history store; SwiftData adds little value at this scale. Load once before accepting commands to prevent a late load replacing new history. Serialize append/clear and persist complete validated snapshots. Failed storage must not roll back the in-memory result. A future asynchronous file store would need revision ordering to prevent stale writes resurrecting cleared history.

Test legacy web decoding as a compatibility fixture, but do not promise automatic browser local-storage migration: the native sandbox cannot simply read it. Native records may add stable IDs/schema metadata. No import feature is in this scope.

Use AVFoundation for impact feedback with a separate random source if sound variation is retained. Preserve off-by-default, material differentiation and rate limiting; native audio interruption/session policy belongs in Platform. Audio failure must leave rolling usable.

## 4. Native conventions that supersede web mechanics

- Use SwiftUI Picker, Stepper, Button, Toggle and accessible lists rather than reproducing HTML control styling. Match layout to available space and Dynamic Type, not device-name checks or a fixed 700 px breakpoint.
- Compact windows stack tray, results and history; wider windows can place results alongside the tray. Keep controls reachable with large text, resizing and iPad multitasking.
- Respect system appearance, safe areas and Reduce Motion. Minimize decorative transitions and camera motion when Reduce Motion is enabled. Review an appropriate presentation for the essential dice motion during the accessibility milestone; this must not introduce a Skip animation control, accelerate physics, or change scoring.
- Announce the completed roll once, expose numeric totals and named colors, and give the 3D tray a concise accessible summary. Never announce every physics frame or rely on color alone.
- Provide focused native keyboard/menu commands on macOS and hardware-keyboard support on iPad. Do not intercept Space when another control owns it.
- Show a useful native loading/failure state and keep results usable if 3D presentation fails. Do not expose “Ray-traced” or GPU details as primary product UI.
- Use localized labels/formatting and stable raw identifiers; do not store localized color names as business data.
- Keep platform conditionals near audio, commands, scene hosting and lifecycle; share domain and SwiftUI presentation wherever practical.

## 5. Review decisions and evidence limits

Review the RealityKit physics adoption and its trajectory trade-offs, shared-history window policy, lifecycle behavior, Reduce Motion policy, and recoverable nonsettling proposal before coding. Choose minimum supported OS versions after checking the intended audience and RealityView availability; existing 27.2 settings are not a recommendation. Remove unintended visionOS support only in an approved setup milestone.

Baseline validation update: the `.gitkeep` duplicate-resource failure is resolved through target build exclusions. Builds succeed for Mac, iPhone Simulator and iPad Simulator. All 15 unchanged web regression tests pass under a checksum-verified temporary Node v24.23.0 runtime. Reference hashes are recorded in `fixtures/reference-manifest.json`. Native unit/UI tests and runtime device checks remain to be added. See the migration plan for detailed progress and remaining gates.

Apple documentation consulted through Xcode DocumentationSearch:

- [SwiftUI model data](https://developer.apple.com/documentation/swiftui/model-data): ownership, Observation and bindings.
- [RealityView](https://developer.apple.com/documentation/realitykit/realityview): native SwiftUI scene presentation for iOS and macOS.
- [PhysicsSimulationComponent](https://developer.apple.com/documentation/realitykit/physicssimulationcomponent): scene gravity, solver configuration and simulation clock.
- [Collision detection](https://developer.apple.com/documentation/realitykit/physics-collision-detection): collision shapes and rigid bodies.
- [Continuous collision detection](https://developer.apple.com/documentation/realitykit/physicsbodycomponent/iscontinuouscollisiondetectionenabled): fast-body collision support.
- [MeshDescriptor](https://developer.apple.com/documentation/realitykit/meshdescriptor): custom mesh geometry.
- [ModelComponent](https://developer.apple.com/documentation/realitykit/modelcomponent): entity rendering with meshes/materials.

The local Apple SwiftUI specialist guidance also informed the Observation proposal. API availability and isolation signatures must be checked again at implementation against the chosen deployment targets.

## 6. Interactive device mode — approved direction

User direction: the phone becomes a closed dice container. The screen is its
floor; its edges are side walls, and an invisible lid at a chosen depth prevents
dice escaping toward the viewer. Dice may bounce above the screen plane and
rest against a side wall when the phone is tilted. Standard tray mode remains
the default and the Mac experience. Offer interactive mode only on supported
iPhone/iPad hardware with available device motion; capability-check at runtime.

Use Core Motion processed device-motion gravity and userAcceleration to drive
RealityKit. Keep the container/camera in device-local coordinates. Transform
sensor axes into scene coordinates consistently with screen orientation and
convert acceleration units to the chosen physical scale. Tilt changes gravity;
shaking introduces apparent acceleration opposite the container's translation.
Do not double-count gravity by using total accelerometer readings as an extra
shake force. Never estimate position by continuously integrating noisy sensors.

Start with gravity and translational shaking, filtered with bounded acceleration
and timestamp-aware sampling. Rotational inertial effects require rotationRate
and additional modeling; gravity alone does not reproduce all rapid rotations.
Evaluate that refinement on hardware rather than claiming perfect physical
fidelity. RealityKit remains the collision solver; isolate Core Motion in Platform
and pass value samples into a small, testable motion-to-scene mapping.

Mode-specific policy is essential: the reference recovery code must not rethrow
a die merely because it rests against a wall or lid. Standard tray scoring uses
world-up; interactive mode introduces a changing gravity direction and a viewer
normal that may not agree. Approved UX: allow free continuous motion,
then record a result only once the phone returns sufficiently face-up and both
the device and dice settle. Re-arm after meaningful motion, so a quiet box does
not append the same result repeatedly. The user approved this scoring rule on 7 December 2026; implementation is pending.

Stop sensor updates on deactivation and scene closure; reset stale sample/filter
state on resume. Changing mode cancels an unfinished roll without scoring it.
Preserve selections/history. Keep controls out of the interactive play area or
place them in an overlay whose footprint does not alter physical walls. Confirm
screen-edge geometry versus safe-area/UI placement during the prototype.

Implementation order: complete standard RealityKit tray first, then add a
separate interactive-mode milestone. Use recorded/synthetic motion for transform,
filtering and scoring-policy tests; use physical hardware for feel, latency,
shake behavior and wall/lid containment. Simulator tests cannot establish those
properties. Minimum deployment versions remain a review decision.

Apple sources checked through Xcode DocumentationSearch:
- [CMDeviceMotion](https://developer.apple.com/documentation/coremotion/cmdevicemotion): gravity, user acceleration and rotation data.
- [Gravity](https://developer.apple.com/documentation/coremotion/cmdevicemotion/gravity): gravity is expressed in the device reference frame.
- [ForceEffectComponent](https://developer.apple.com/documentation/realitykit/forceeffectcomponent): native force application options, subject to deployment availability.

## 7. Material and lighting direction — 8 December 2026

User requested a realistic lacquered wood box with felt, rounded dice, recessed
pips and lighting that emphasizes physical materials. The first art pass uses
RealityKit physically based materials: procedural wood color with clearcoat,
felt color/normal maps at high roughness, ivory with a polished coating, dark pip
interiors and brass rim inlay. A warm shadow-casting directional key, cooler point
fill and procedurally generated studio image-based light provide illumination
and broad specular reflections. This is real-time PBR and shadow mapping, not
hardware ray tracing or path tracing; no supported full-ray-tracing toggle was
found in the RealityView API search. No third-party renderer was introduced.

D6 visuals now use a custom rounded surface mesh with actual concave pip bowls.
The mesh is built once per scene and shared among dice. Face labeling still comes
from the reference-tested catalog. Visual recesses do not become physical holes:
the current collision shape remains a simple box, preserving the existing solver
setup until rounded convex collision behavior is characterized. This difference
is deliberate and must not be represented as exact physical geometry parity.

The screen now emphasizes the tray above its controls, with a dark green table
palette, warm ivory type, gold accents and a side panel at wider window sizes.
The art direction currently opts into dark appearance; automatic light appearance
and a full accessibility audit remain future work. Static display dice populate
the ready tray without creating a result or history record.

Concepts: surface normals define light response; changing a normal map suggests
fine fibers but cannot change an object's outline. The rounded silhouette and pip
depressions therefore use vertices. Clearcoat adds a glossy layer over the wood's
base response; roughness controls how broad highlights become. Environment light
supplies reflection content even when the camera background stays plain.

### Interactive implementation update

The initial D6 mode now uses `CMMotionManager.deviceMotionBody` attached to the
tray's UIKit view. Apple's current API transforms gravity, user acceleration and
rotation rate into that view's display coordinates. A pure value policy maps
screen (x,y,z) to scene (x,z,-y), filters and caps shaking, and gates face-up scoring.
Hardware-unavailable platforms retain Classic mode. The camera looks straight
down into a window-filling rectangular tray. A value-type `TrayViewport` derives
box proportions, scoring bounds and camera framing from the available view size.
Only static box parts stretch; dice dimensions, floor height and gravity retain
their meter-based values. Resizing cancels the pending throw and resets the dice
without changing recorded history. Physical sensor validation remains outstanding.

Interactive mode hides all app controls by default: the tray automatically fills
the display in portrait and landscape. A tap reveals Exit, dice count/history,
and status overlays; another tray tap hides them. System bars also hide while
playing. Revealed controls respect the safe area; history uses a sheet that suspends
sensor sampling. SwiftUI's task identity combines scene activity and sheet state,
so returning from the background does not restart motion under an open sheet.
Classic and Interactive retain the same RealityView identity. Mode changes resize
its viewport and reconfigure the existing camera and static box instead of
replacing the Metal renderer. This also keeps sensor ownership stable.

An upright/face-down entry shows a brief placement hint until the device has been
laid face-up once. Finger drags project their screen segment onto each die's
height; only crossed dice receive an impulse. Speed controls strength, capped at
2 m/s of added lateral velocity with at most 0.25 m/s lift. An off-center hit also
adds angular impulse. Each die receives at most one push per drag, preventing
touch-event frequency from multiplying the force. Global gesture coordinates are
converted through the RealityView's measured frame to account for safe areas.

A DEBUG-only simulator launch argument, `--preview-interactive-box`, exposes the
layout for verification without supplying synthetic motion or recorded results.
Production availability still requires Core Motion hardware.

Source: [deviceMotionBody](https://developer.apple.com/documentation/coremotion/cmmotionmanager/devicemotionbody),
consulted through Xcode DocumentationSearch against the current SDK. This API's
availability must be reconsidered when release deployment targets are selected.


### All native die shapes

`PolyhedralDie` is an immutable, Sendable value containing reference vertices,
beveled surfaces, and label placement. The generated `DieShapeCatalog` caches
these values. `PolyhedralDieRenderer` owns RealityKit mesh and text construction
on the main actor, keeping framework objects out of domain geometry. Scene-owned
templates share resources through recursive cloning; per-roll entities own their
poses and physics. Settlement uses each kind's hull instead of a fixed cube
center height. Original face mappings remain the behavioral authority, while
RealityKit determines the actual motion and final orientation.


### Initial release availability

The iPhone release offers D6, Colors, D8, D10, and D12 through a shared
`DieKind.availableCases` list. D20 remains in the domain and geometry catalog
but is excluded from menus and scene template preparation until natural
settling is reliable. See [issue #7](https://github.com/Macromullet/die-roller/issues/7).
Polyhedral collision hulls use the underlying numbered faces, while rendering
retains the decorative bevels. Automatic recovery nudges were rejected and removed;
strict scoring and the existing retry behavior remain.
