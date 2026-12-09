# Roll Room

Roll one to five D6, D8, D10, D12, D20, or six-color dice in a ray-traced walnut and felt tray. The result comes from the faces that land up, not from numbers picked before the animation.

**[Open the live app](https://macromullet.github.io/die-roller/)**

[Support](SUPPORT.md) · [Privacy policy](PRIVACY.md)

The native iPhone version uses SwiftUI, RealityKit, and Core Motion. It offers
D6, Colors, D8, D10, and D12, with Classic rolls and a full-screen Interactive
tray that responds to tilt, shakes, and finger pushes. D20 is deferred in the
native release; the web reference retains all original dice and features.

## Run locally

Clone or download the repository, then open `web/index.html` in a browser. Keep `web/styles.css` and `web/js/` in their existing locations. No installation, local server, network connection, or build step is required.

Choose a die type and quantity, then click **Roll dice** or press **Space**. Numbered rolls show a total; **Colors** shows the name of each upward face. Use the speaker button to enable impact sounds or **Skip animation** to see the result sooner. Recent rolls are saved when the browser allows local storage. Browsers without WebGL 2 use the simpler compatibility view with the same physics.

## Develop

- `web/index.html` and `web/styles.css`: page, theme, and responsive layout.
- `web/js/app.js`: controls, animation loop, roll history, and sound.
- `web/js/geometry.js`, `web/js/dice-catalog.js`, and `web/js/physics.js`: shared geometry, die shapes, collisions, and scoring.
- `web/js/camera.js`, `web/js/shaders.js`, `web/js/ray-tracer.js`, and `web/js/canvas-renderer.js`: camera framing and both renderers.

Run the physics regressions with Node.js 18 or newer:

```sh
cd web
node --test
```

The static web app lives in `web/`. `.github/workflows/pages.yml` runs the web
regressions on pull requests and publishes only `web/` after pushes to `main`.
GitHub Pages must use **GitHub Actions** as its publishing source. Native source,
fixtures, and repository documentation are not included in the website artifact.
Support and privacy documents are linked directly on GitHub.
The custom domain is `rollroom.centerofnothing.com`, recorded in `web/CNAME`
and configured in GitHub Pages settings. Actions deployments use the Pages
setting rather than reading the CNAME file. DNS points to `macromullet.github.io`
(no repository path).

Start with [How Roll Room works](docs/how-it-works.md), then follow the developer primers on [the app loop](docs/app-loop.md), [geometry and physics](docs/physics.md), and [rendering](docs/rendering.md).

## Repository layout

```text
web/                        Original JavaScript reference application and tests
native/
    RollRoom.xcodeproj/      Native Xcode project
    App/
        Models/             Domain types and rules
        Views/              SwiftUI screens and components
        Services/           Application operations and persistence
        Platform/           Apple framework integrations
    Tests/                  Native domain, geometry, and motion tests
fixtures/                   Shared reference data for both implementations
docs/
    architecture.md         Responsibilities and boundaries
    migration-plan.md       Incremental native migration plan
AGENTS.md                   Persistent development and mentoring instructions
```

Open `native/RollRoom.xcodeproj` in Xcode to work on the native app.
Select the `MyApp` scheme and an iPhone to build the app. Select the
`RollRoomTests` scheme and My Mac, then use Product > Test to run
the domain tests in `Tests/`. The Swift links in `Tests/` point to production domain
sources for tests that do not need an app host. `fixtures/reference-manifest.json`
records the unchanged web reference.

See [release preparation](docs/release-preparation.md) for store copy, submission
status, and remaining release tasks. The initial native release is free and
iPhone-only; deployment currently requires iOS 27.2.

See [reference fixtures](fixtures/README.md) for deterministic catalog/scoring export and verification.
