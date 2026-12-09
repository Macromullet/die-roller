# How Roll Room works

Roll Room does not pick two numbers and animate dice to match. It launches rigid bodies, advances them in small steps, and reads their upward-facing sides once they settle. The renderer draws those bodies but never decides the result.

```text
Roll button or Space
    -> app: launch dice and schedule frames
    -> physics: move bodies, resolve contacts, detect settling
    -> camera + renderer: draw the current poses
    -> app: read upward faces, show total, save recent rolls
```

| Start here | Read this to learn |
| --- | --- |
| [App loop and UI](app-loop.md) | How browser frames drive fixed physics steps, how the renderer is selected, and when the UI updates. |
| [Geometry and physics](physics.md) | How a quaternion becomes a die pose, why off-center impacts create spin, and how the rail sweep prevents tunneling. |
| [Camera and rendering](rendering.md) | How both views share a camera, how the GPU traces rounded boxes and recessed pips, and how Canvas 2D handles occlusion. |

## What is shared

[Geometry](../web/js/geometry.js) owns the tray dimensions, D6 face numbers, and pip locations. The [dice catalog](../web/js/dice-catalog.js) defines the original color palette and the polyhedral faces, edges, and bevel planes. [Physics](../web/js/physics.js) updates the dice in place. [The app](../web/js/app.js) hands the latest poses to either renderer. That separation lets the app switch rendering modes without restarting a throw. The pip cavities affect appearance, not mass or collisions.

## Why classic scripts?

The [HTML](../web/index.html) loads relative classic scripts with `defer`, in dependency order: geometry, dice catalog, physics, camera, shaders, the renderers, then the app. Each file keeps implementation details local and exposes the pieces another script needs through `RollRoom`. The shaders are JavaScript strings, not assets loaded with `fetch()`.

This keeps double-clicking `index.html` a supported way to run the app: native module imports and shader fetches would require different handling on `file:` URLs. The same files also work on a static host. Geometry and physics additionally expose CommonJS entry points for the [Node regression suite](../web/test-wall-physics.cjs).
