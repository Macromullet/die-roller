# How Roll Room works

## From click to result

1. [The app](../js/app.js) asks the physics engine to launch the selected dice with randomized positions, orientations, and velocities.
2. The browser's animation loop feeds elapsed time into the simulation in fixed **1/240-second** steps. The active renderer draws the latest pose. **Skip animation** advances the same simulation without drawing intermediate poses.
3. [The physics engine](../js/physics.js) waits for movement to stay below its settling thresholds. A die that rests at an angle is nudged; a die that escapes or gets stuck on the rim is dropped back into the tray.
4. The engine finds the face whose outward normal is closest to pointing straight up. The app displays those face values, adds them for the total, and records the last six rolls.

## Physics and geometry

[Shared geometry](../js/geometry.js) defines the dice, numbered face mapping, and tray dimensions. Each die is a rounded box with a position, quaternion orientation, linear velocity, and angular velocity. Gravity pulls it down; contact impulses change both velocities. Felt, wood, and dice have different friction and bounce values.

Rail collisions check the whole rounded die against finite pieces of wood. Near a rail, the solver limits travel using both linear speed and the motion of the spinning corners, then checks the next pose before accepting it. That stops fast throws from tunneling through the wood without adding an invisible wall above the rim. Pips are visual: their cavities do not change the collision shape.

The physics code does not depend on the DOM or graphics. It accepts a random function and an impact callback, so the [regression tests](../test-wall-physics.cjs) can replay seeded throws and the browser can play sounds without coupling audio to collision resolution.

## Drawing the tray

[The camera](../js/camera.js) fits the tray and the dice to the available viewport. Both renderers use it:

- The [WebGL 2 renderer](../js/ray-tracer.js) sends the pose of each die to the GPU. Its [shaders](../js/shaders.js) trace rays against the tray and dice, generate the felt and wood grain, and cut recessed pips from the dice. Moving dice use a lower render resolution when needed; still frames accumulate samples for softer shadows and cleaner edges.
- The [Canvas 2D renderer](../js/canvas-renderer.js) projects shaded faces and clips dice behind the tray walls. It does not ray-trace materials, but uses the same poses, face values, and camera.

## Loading from disk

The HTML loads ordered, relative classic scripts with `defer`. They share the `RollRoom` namespace, with geometry loaded before anything that uses it and `app.js` last. The shader source is kept in a JavaScript file rather than fetched separately. This lets the same files run directly from a `file:` URL or on a static host like GitHub Pages.
