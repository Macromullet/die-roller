# Roll Room app icon

Created with the built-in imagegen tool. The opaque 1024 × 1024 master and macOS size variants are in `native/App/Assets.xcassets/AppIcon.appiconset/`.

The illustration uses an ivory die, emerald felt, and a restrained walnut accent. The square artwork has no baked-in corner mask or text. iOS and iPadOS use the 1024-pixel universal asset; macOS has explicit 1× and 2× sizes from 16 through 512 points. Dark and tinted appearances use the system's automatic treatment; this is a flattened asset, not a layered Icon Composer icon.

Guidance: [Apple app icon HIG](https://developer.apple.com/design/human-interface-guidelines/app-icons) and [asset catalog configuration](https://developer.apple.com/documentation/xcode/configuring-your-app-icon).

The MyApp target selects `AppIcon` through `ASSETCATALOG_COMPILER_APPICON_NAME` in `native/RollRoom.xcodeproj/project.xcproj`. The tool rejected the valid setting, so it was added directly to the project configuration.

## Generation prompt

Create a premium 1024x1024 square full bleed opaque app icon for Roll Room. One large rounded ivory die with recessed black pips, top five, left one, right three, physically coherent three quarter view on deep emerald felt. Soft beautiful studio lighting, warm highlights, soft contact shadow. Simple bold composition readable at small sizes. No text, no rounded outer corners, no border, no mockup. Central die occupies 64 percent of canvas width. Tiny restrained warm walnut accent at bottom edge only.
