# Camera and rendering

**Read alongside:** [camera.js](../web/js/camera.js), [ray-tracer.js](../web/js/ray-tracer.js), [shaders.js](../web/js/shaders.js), and [canvas-renderer.js](../web/js/canvas-renderer.js).

## Two views of the same scene

Both renderers get world-space centers and the three rotated axes of each die. They share the eye position and camera basis: forward points into the scene, right spans the viewport, and up is perpendicular to both. `cameraSlope()` divides a point's right and up components by its depth. This gives perspective: the same movement appears smaller farther from the eye.

`cameraFrame()` fits the projected tray corners and the dice's bounds inside the scene, with margins for the overlay and edges. It keeps the aim anchored near the tray center and expands the view as needed for airborne dice. Canvas 2D projects world points into pixels; WebGL goes the other way and builds a ray for each pixel from the same camera parameters.

## WebGL: rays instead of die meshes

`rayTracer()` compiles the shaders, prepares a texture-backed framebuffer, and uploads die centers, rotation matrices, and camera settings each draw. The vertex shader draws one triangle covering the screen. The fragment shader decides what each pixel sees:

1. **Start a ray at the eye.** `trace()` looks for the nearest hit against the backdrop plane, felt, wooden rails, and dice. The rails are generated from the same geometry constants used in physics.
2. **Find the rounded surface.** `roundedRay()` intersects a box outline first to skip empty space, then advances the ray using a signed distance function until it reaches the curved surface. For dice, the ray is transformed into die-local coordinates so the same function works at any orientation.
3. **Cut the pips.** `pipCenter()` uses the face and its pip mask to locate a candidate cavity. When a ray hits inside the pip's opening, `pipCut()` advances it to the inner surface of a sphere and uses the inward-facing cavity normal. The divot is part of the shading geometry, not a dot painted on the face.
4. **Shade the hit.** World-space noise makes the felt nap and the walnut grain without image textures. Visibility rays toward an area light provide shadows; shiny surfaces also use a reflection ray. This is a bounded real-time renderer with approximate lighting, not a full multi-bounce path tracer.

The color cube keeps the rounded-box intersection and uses its face direction to look up a color instead of cutting pips. For D8 through D20, the shader clips the ray against the catalog's convex planes. If it hits a numbered face rather than a bevel, it projects the value onto that face's local two-dimensional basis.

During movement, the renderer can reduce internal resolution if frames are slow, while keeping the canvas the same size on the page. A still frame starts with sample zero, then blends jittered samples into the framebuffer for cleaner edges and softer shadows. Resize and roll completion reset accumulation so it doesn't mix unrelated views.

## Canvas 2D: polygons and clipping

The fallback builds flat tray polygons and beveled dice, culls faces that point away from the eye, and shades what remains. It projects flat pip shapes onto the same numbered faces and uses gradients for soft contact shadows.

Drawing the farthest polygons first is not sufficient when a rail covers only part of a die. The renderer builds a viewing volume behind each visible wall using the wall plane and rays from the eye through its edges. It clips the die polygon against that volume, then subtracts the hidden part with an even-odd Canvas clip. The portion that actually rises above the rim stays visible.

**Try it:** open the app with WebGL disabled to inspect the fallback. Compare a die bouncing near the front rail in each view. If the result is wrong in both views, start at scoring or physics; if only one view draws the wrong face or clips it incorrectly, start in that renderer.
