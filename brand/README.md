# MOVZI Flutter assets

## Installation

- Merge `android/app/src/main/res/` into your project at that path. Keep unrelated resources and use `@mipmap/ic_launcher` in AndroidManifest.xml. The API 26 XML references the transparent foreground and a separate colour resource.
- Replace `ios/Runner/Assets.xcassets/AppIcon.appiconset/` with the included directory. Keep the Runner target’s icon set named AppIcon. The iPhone and iPad entries share PNGs where the point size and scale match. The marketing image is 1024 × 1024 at 1×. Only applicable scale slots are included.
- Merge `web/` into the project root. Keep the standard Flutter manifest icon paths. In web/index.html point the apple-touch-icon link to `apple-touch-icon.png` and the favicon link to `favicon.png`. Keep the maskable entries marked with purpose `maskable`.
- Copy `brand/` to the project root. Register `- brand/` under `flutter.assets` in pubspec.yaml for bundled assets. Load PNGs with Image.asset. SVGs contain paths only and require an SVG renderer if used directly in Flutter.

## Reproduction notes

The standalone PNG supplied the double arc, pointed speed lines and split i. I manually traced the visible contours and uppercase letters as Bézier paths to preserve their edges at different sizes. SVGs use the dark-background artwork. The PNG suffix describes the intended background. For light surfaces, the white portions use the board’s dark ink while the accent stays lime. The source supplies no separate full light wordmark.

The icon and splash follow the board’s single arc, rounded streaks and lime ZI. I reconstructed these curves, the lettering and the sampled gradients to remove the mockup lighting, frame and compression. Each size was rendered from paths. Ordinary icons above 96 px use the main lockup. At 96 px and below the enlarged mark stands alone. Adaptive and maskable icons use the mark alone with extra clearance. All iOS files are opaque squares. The Android foreground fits within the central 66% circle.

The splash uses the visible phone screen proportions. Paint #01201A behind it and align the waves with the bottom edge. The text was extracted from the board to retain the original Arabic shaping and punctuation. The image is an in-app composition. Native launch screens need platform configuration. Keep the artwork unmirrored in RTL layouts.

The social image preserves the source card and both Arabic lines. I removed the outer black surround and centred the intact landscape card on a transparent square. Its lime panel remains part of the design. All brand PNGs include real transparency. Logo canvases follow the traced bounds.

## Inventory

| Project path | Pixels or format |
| --- | --- |
| `README.md` | Markdown |
| `android/app/src/main/res/drawable/ic_launcher_foreground.png` | 432 × 432 |
| `android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml` | XML |
| `android/app/src/main/res/mipmap-hdpi/ic_launcher.png` | 72 × 72 |
| `android/app/src/main/res/mipmap-mdpi/ic_launcher.png` | 48 × 48 |
| `android/app/src/main/res/mipmap-xhdpi/ic_launcher.png` | 96 × 96 |
| `android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png` | 144 × 144 |
| `android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png` | 192 × 192 |
| `android/app/src/main/res/values/ic_launcher_background.xml` | XML |
| `brand/colours.md` | MD |
| `brand/logo-full-dark.png` | 1210 × 1200 |
| `brand/logo-full-light.png` | 1210 × 1200 |
| `brand/logo-full.svg` | SVG |
| `brand/logo-mark-dark.png` | 1002 × 906 |
| `brand/logo-mark-light.png` | 1002 × 906 |
| `brand/logo-mark.svg` | SVG |
| `brand/logo-wordmark-dark.png` | 1204 × 246 |
| `brand/logo-wordmark-light.png` | 1204 × 246 |
| `brand/social-1080.png` | 1080 × 1080 |
| `brand/splash.png` | 532 × 1118 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json` | JSON |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png` | 1024 × 1024 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@1x.png` | 20 × 20 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@2x.png` | 40 × 40 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@3x.png` | 60 × 60 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@1x.png` | 29 × 29 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@2x.png` | 58 × 58 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@3x.png` | 87 × 87 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@1x.png` | 40 × 40 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@2x.png` | 80 × 80 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@3x.png` | 120 × 120 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@2x.png` | 120 × 120 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@3x.png` | 180 × 180 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@1x.png` | 76 × 76 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@2x.png` | 152 × 152 |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-83.5x83.5@2x.png` | 167 × 167 |
| `web/apple-touch-icon.png` | 180 × 180 |
| `web/favicon.png` | 32 × 32 |
| `web/icons/Icon-192.png` | 192 × 192 |
| `web/icons/Icon-512.png` | 512 × 512 |
| `web/icons/Icon-maskable-192.png` | 192 × 192 |
| `web/icons/Icon-maskable-512.png` | 512 × 512 |
