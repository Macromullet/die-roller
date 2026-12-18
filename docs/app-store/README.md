# App Store screenshots

The `screenshots/` directory contains original simulator captures of the native
app, not generated mockups. Portrait JPEGs are 1320 × 2868 pixels with no alpha
channel, matching Apple's large Dynamic Island iPhone screenshot specifications.

Suggested order: Classic D6, Classic D12, Colors, recent throws, then Interactive
captures if present. Upload the images in App Store Connect's iPhone screenshot
section. Review them alongside the final submitted build.

The simulator's DEBUG interactive-preview launch argument exposes the same
Interactive UI without claiming to simulate Core Motion input. Motion behavior
still needs physical-iPhone verification. The screenshot build includes the new
Privacy Policy link; uploaded build 1 predates that link and needs replacement
before submission.

Reference: https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/
