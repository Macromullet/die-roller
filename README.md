# Roll Room

Roll one to five six-sided dice in a ray-traced walnut and felt tray. The result comes from the faces that land up, not from numbers picked before the animation.

**[Open the live app](https://macromullet.github.io/die-roller/)**

## Run locally

Clone or download the repository, then open `index.html` in a browser. Keep `styles.css` and the `js/` folder next to it. No installation, local server, network connection, or build step is required.

Choose the number of dice, then click **Roll dice** or press **Space**. Use the speaker button to enable impact sounds or **Skip animation** to see the result sooner. Recent rolls are saved when the browser allows local storage. Browsers without WebGL 2 use the simpler compatibility view with the same physics.

## Develop

- `index.html` and `styles.css`: page, theme, and responsive layout.
- `js/app.js`: controls, animation loop, roll history, and sound.
- `js/geometry.js` and `js/physics.js`: shared tray and die geometry, collisions, and scoring.
- `js/camera.js`, `js/shaders.js`, `js/ray-tracer.js`, and `js/canvas-renderer.js`: camera framing and both renderers.

Run the physics regressions with Node.js 18 or newer:

```sh
node --test test-wall-physics.cjs
```

GitHub Pages can serve the repository root as static files. No custom build workflow is needed.

Start with [How Roll Room works](docs/how-it-works.md), then follow the developer primers on [the app loop](docs/app-loop.md), [geometry and physics](docs/physics.md), and [rendering](docs/rendering.md).