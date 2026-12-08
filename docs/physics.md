# Geometry and physics

**Read alongside:** [geometry.js](../web/js/geometry.js), [physics.js](../web/js/physics.js), and [test-wall-physics.cjs](../web/test-wall-physics.cjs).

## A die is a pose and two velocities

World Y points up; the felt plane is at `y = 0`. A die's `p` is its center, `q` is its orientation quaternion, and `v` and `w` are its linear and angular velocities. `basis(q)` supplies the three world-space directions of the die's local axes. Both a renderer and the collision code can turn a point on the die into a world-space point by multiplying it by that basis and adding the center.

The collider is a cube core expanded by a rounding radius. Its half-width is `CORE + RADIUS`. For example, `bodyExtent(d, 1)` projects the rotated core onto the world Y axis and adds the radius. Subtract it from the center's Y coordinate to find the body's lowest point, even when a corner points down.

**Scoring uses orientation, not position.** `topFace()` compares the face normals with world up. Cubes use their three signed axes. At the identity orientation, local +Y points up: the numbered cube reads 1, and the color cube reads Pink. Polyhedral dice use the face normals and values from the catalog.

The rounded cube keeps its existing collider. The other dice use their own unbeveled convex hulls for collision and scoring; the renderers trim those hulls along their edges and vertices to show bevels. One throw uses one die type.

## Why a hit changes spin

`step(dice)` applies gravity and a little damping, then gathers felt and die-to-die contacts. A contact uses the velocity at the contact point, not just at the center:

```text
point velocity = linear velocity + angular velocity × lever arm
lever arm      = contact point - die center
```

An impulse pushes along the contact normal and also changes angular velocity through that lever arm. A corner hit can therefore flip a die rather than merely reversing its direction. A second impulse acts across the surface, limited by friction and the normal impulse. The solver iterates through contacts because correcting one point on a face can affect another. Felt adds rolling resistance after contact resolution.

The felt plane tests rounded core corners or polyhedral vertices against a flat surface. Die pairs first check separation along face normals and cross products of edge directions. Cube pairs build contacts by clipping a face or finding closest points on two edges; polyhedral pairs use their support features on the selected axis.

## How fast dice stay inside solid wood

The rails are finite rounded boxes, not infinitely tall planes. `railSeparation()` first rules out distant objects with cheap bounds and axis checks. Near a rail, it looks for closest points between both cores, including rail vertices against die faces and edge against edge, then accounts for both rounding radii. Checking only die corners would miss a face that spans a narrow rail.

`moveWithRails()` estimates how far the fastest point can travel from linear speed plus angular speed times the die's bounding radius. It uses the current gap to limit each move; if a proposed pose penetrates past the tolerance, it searches for an earlier acceptable pose. This addresses **tunneling**, where a die moves from one side of a wall to the other between collision checks. A die that legitimately clears the finite rim can still go over it.

## When a throw is done

`advance()` runs one step and checks recovery and settling. It drops a die back in when its body clears the outer bounds or it stays perched on the rim, and nudges tilted dice that have stopped moving. Otherwise it waits for all dice to stay below the speed thresholds and have a sufficiently upward-facing side. It returns a settled flag; the app then reads each value.

## Replay a throw without a browser

Run this with Node from the repository root. Supplying a seeded function makes the sequence repeatable; the production default is `Math.random`.

```js
const createPhysics = require('./js/physics.js');

let seed = 12019;
const { launch, advance, topFace } = createPhysics({
  random() {
    seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0;
    return seed / 2 ** 32;
  },
});

const state = { dice: launch(2), quiet: 0 };
for (let i = 0; i < 3600; i++) {
  if (advance(state)) {
    console.log(state.dice.map(die => topFace(die).value));
    break;
  }
}
```

The tests also construct specific poses: a face spanning the rail, a high-speed impact, an inside-corner hit, and a die that genuinely clears the rim. Start with a fixture like these when tuning contact behavior; random rolls alone may rarely exercise the case you're fixing.
