# Finis

## Build, test, and run

- Test the portable core: `cd Packages/FinisCore && swift test`
- Build the app: `xcodebuild -project Finis.xcodeproj -scheme Finis -configuration Debug build`
- Build a release app: `xcodebuild -project Finis.xcodeproj -scheme Finis -configuration Release build`
- Build and launch: `scripts/run.sh` (optionally `scripts/run.sh Release`). Quits any running Finis first; build log at `build/last-build.log`.
- Workflow rule: after every checkpoint or code change, run `scripts/run.sh` so the user sees the latest app. The user does not run from Xcode.

## Architecture

- `Packages/FinisCore` contains platform-independent domain and persistence logic. Its source files may import **Foundation only** so the package remains reusable from Swift on Windows.
- `Finis` is the macOS presentation and platform-adapter target. SwiftUI views talk to observable view models; view models call the core engine and repositories.
- Keep AppKit, SwiftUI, persistence adapters, and other platform frameworks out of `FinisCore`.
- Persisted models should remain Codable and tolerate missing fields with defaults when introducing new properties.

## App structure

- `RootView` is a custom flat layout (no `NavigationSplitView`): `SidebarView` (fixed 200pt), a 1px hairline, and the page content, all over `StarfieldBackground`. The window uses `.windowStyle(.hiddenTitleBar)` with background dragging; content is padded by `Theme.Layout.titleBarInset` so nothing sits under the traffic lights. Sidebar sections (Focus, Collection, Calendar, Settings) are defined by `AppSection` in `App/AppNavigation.swift`. Settings live in the sidebar (⌘, navigates there) rather than a separate Settings window.
- The app is always dark: `AppDelegate` forces `NSApp.appearance` to `.darkAqua` at launch so menus, alerts, and dialogs match. There is no theme setting.
- The focus-length control is `Components/ArcDial`: a 70% arc around the planet, draggable when idle, showing remaining time while running.
- Shared duration formatting lives in `Components/DurationFormat.swift`.

## Design system

- Flat, minimal mono, web-style: pure black base, white/gray text hierarchy, 1px white hairlines (~10%), one accent (`#7DD3FC`, used sparingly) plus a warm gold for coins, small radii, no materials, vibrancy, or heavy shadows.
- All tokens (palette, radii, spacing, layout, typography) live in `Design/Theme.swift`, along with `Hairline` and `.hairlineBorder()`. Use them instead of literal colors, fonts, or system semantic styles.
- Controls are custom SwiftUI (they also render in `ImageRenderer`): `.buttonStyle(.primary | .secondary | .ghost)` (`Design/FlatButtonStyle.swift`), `.toggleStyle(.flat)`, and `FlatSlider`. Don't use `.borderedProminent`, `.bordered`, `Form`, or other AppKit-backed controls.
- `Design/StarfieldBackground.swift` draws ~260 seeded stars (stable across launches and resizes) in a static `Canvas`; only the ~12% twinkling subset redraws, inside a 30 fps `TimelineView` that pauses when Reduce Motion is on or the "Twinkling stars" setting (`AppSettings.twinklingStars`) is off.
## Planets

- `FinisCore/Planets/Planet.swift` holds `PlanetID` constants and `PlanetCatalog.all` (display order, kind, rarity, imagery, summary, parent). Game rule: each planet can be owned at most once; never award duplicates. Ids must stay unique (tested).
- Rendering lives in `Finis/Visualizers`. `PlanetVisualizer(planetID:isAnimating:)` is the only public view; it looks up `PlanetAppearance` and draws:
  - real bodies: `PlanetSphere.metal` (`planetSphere`, a `[[ stitchable ]]` `.colorEffect` shader) wraps the equirectangular `<id>-map` onto an orthographic sphere with rotation, tilt/inclination, soft Lambert lighting, limb darkening, an optional atmosphere rim and halo, tint/haze, and a fill color for never-imaged (black) map regions. Saturn's rings use `planetRings`, drawn behind and in front of the globe.
  - exoplanets: a `Canvas` circular crop of the `<id>-art` artist's concept with a slow drift and rim glow.
- `PlanetTextures` downsamples maps so shaders sample about one texel per pixel. Visual tuning is per-planet config only; keep the shader shared.
- To add a planet: add the imageset(s) to `Resources/Planets.xcassets` (`<id>-map` 2:1 equirectangular, or `<id>-art`), a credit entry in `Resources/PlanetCredits.json` (shown in Collection → Image credits; CC BY must be credited), a `PlanetID` + `PlanetCatalog` entry (update the catalog count test), and one `PlanetAppearance` registry entry.
- `ImageRenderer` executes the shaders (useful for offscreen checks), but it doesn't render `ScrollView` content and `NSView.cacheDisplay` doesn't capture shader output. The app is sandboxed, so debug output must go to its container's temp directory.

## Xcode project notes

- `Finis.xcodeproj/project.pbxproj` was hand-written. Keep the `PBXFileReference` for `Finis.app` (the target's `productReference`); without it Xcode builds but cannot launch the app. The shared scheme's `BuildableName` must be `Finis.app`.
- Sources are picked up automatically via `PBXFileSystemSynchronizedRootGroup`; no project edits are needed to add files under `Finis/`.
