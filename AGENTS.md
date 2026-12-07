# Finis

## Build, test, and run

- Test the portable core: `cd Packages/FinisCore && swift test`
- Build the app: `xcodebuild -project Finis.xcodeproj -scheme Finis -configuration Debug build`
- Build a release app: `xcodebuild -project Finis.xcodeproj -scheme Finis -configuration Release build`
- Build and launch: `scripts/run.sh` (optionally `scripts/run.sh Release`). Quits any running Finis first; build log at `build/last-build.log`.
- Workflow rule: after every checkpoint or code change, run `scripts/run.sh` so the user sees the latest app. The user does not run from Xcode.

## Architecture

- `Packages/FinisCore` contains platform-independent domain and persistence logic. Its source files may import **Foundation only** so the package remains reusable from Swift on Windows.
- `Finis` is the macOS presentation and platform-adapter target. SwiftUI views talk to observable view models; view models call the core engines and stores.
- `PlayerStore` (core, `@MainActor`) is the single source of truth for `PlayerProfile` and the only owner of its repository. All mutations go through `update { profile in ... }`, which saves and then calls `onChange`. `FocusEngine` and `ChestEngine` both take the store; never give anything else the profile repository. On the app side `PlayerModel` (`@Observable`) mirrors the profile via `onChange`; views read balance, ownership, and the focus planet from it.
- Keep AppKit, SwiftUI, persistence adapters, and other platform frameworks out of `FinisCore`.
- Persisted models should remain Codable and tolerate missing fields with defaults when introducing new properties.

## App structure

- `RootView` is a custom flat layout (no `NavigationSplitView`): `SidebarView` (fixed 200pt, no separator line) and the page content, all over `StarfieldBackground`. The window uses `.windowStyle(.hiddenTitleBar)` with background dragging; content is padded by `Theme.Layout.titleBarInset` so nothing sits under the traffic lights. Sidebar sections (Focus, Collection, Shop, Calendar, Settings) are defined by `AppSection` in `App/AppNavigation.swift`; select pages with `AppNavigation.select(_:)`. Settings live in the sidebar (⌘, navigates there) rather than a separate Settings window.
- Focus mode: while a session is running or its result is showing (`FocusViewModel.isImmersive`), `AppNavigation.isLocked` pins the page to Focus, ⌘, is disabled, and `RootView` fades and collapses the sidebar (0.7s smooth) so the dial glides to the window center; it returns when the user taps Done. With Reduce Motion it fades through instead. The starfield sits outside the animated content.
- The app is always dark: `AppDelegate` forces `NSApp.appearance` to `.darkAqua` at launch so menus, alerts, and dialogs match. There is no theme setting.
- The focus-length control is `Components/ArcDial`: a 70% arc around the planet, draggable when idle, showing remaining time while running.
- Shared duration formatting lives in `Components/DurationFormat.swift`.

## Design system

- Flat, minimal mono, web-style: pure black base, white/gray text hierarchy, 1px white hairlines (~10%), one accent (`#7DD3FC`, used sparingly) plus a warm gold for asteroids (the currency), small radii, no materials, vibrancy, or heavy shadows.
- All tokens (palette, radii, spacing, layout, typography) live in `Design/Theme.swift`, along with `Hairline` and `.hairlineBorder()`. Use them instead of literal colors, fonts, or system semantic styles.
- Controls are custom SwiftUI (they also render in `ImageRenderer`): `.buttonStyle(.primary | .secondary | .ghost)` (`Design/FlatButtonStyle.swift`), `.toggleStyle(.flat)`, and `FlatSlider`. Don't use `.borderedProminent`, `.bordered`, `Form`, or other AppKit-backed controls.
- `Design/StarfieldBackground.swift` draws ~260 seeded stars (stable across launches and resizes) in a static `Canvas`; only the ~12% twinkling subset redraws, inside a 30 fps `TimelineView` that pauses when Reduce Motion is on or the "Twinkling stars" setting (`AppSettings.twinklingStars`) is off.

## Currency, ownership, and chests

- The currency is **asteroids** (`PlayerProfile.asteroids`, `RewardPolicy.asteroids(forFocusedDuration:)`): ⌊100·t²⌋ for a completed session of t hours; abandoned sessions earn nothing. Profiles saved with the legacy `coins` key decode into `asteroids`. The UI glyph is `Components/AsteroidIcon` (a flat rock `Path`); use `AsteroidAmount` for prices.
- Ownership: `PlayerProfile.ownedPlanets` (`OwnedPlanet { id, unlockedAt }`, in unlock order) and `focusPlanet` (shown on the Focus page). Earth is the free starter planet: new and legacy profiles always own it and default `focusPlanet` to it; on decode duplicates are dropped and an unowned focus planet falls back to Earth.
- No duplicates (user rule): `ownedPlanets` is `private(set)`; add planets only with `unlock(_:at:)`, which returns `false` for owned or unknown ids. `PlayerStore.setFocusPlanet(_:)` throws `PlayerStoreError.planetNotOwned` for unowned planets.
- Chests (`FinisCore/Chests`): `ChestTier` holds names, costs, and odds as data.
  - Supply Pod 175 · common 70 / rare 25 / epic 5 / legendary 0
  - Expedition Cache 525 · 35 / 40 / 20 / 5
  - Deep Space Vault 1400 · 0 / 30 / 45 / 25
- A chest only yields unowned planets: roll a rarity with the tier's odds restricted to rarities that still have unowned planets (renormalized); if all of those have zero odds, pick among them uniformly; then pick uniformly within the rarity. `ChestEngine.open(_:) throws(ChestError)` (`.insufficientAsteroids`, `.collectionComplete`, `.saveFailed`) deducts the cost and unlocks in one store update. Randomness is an injected `RandomNumberGenerator`. `PlayerProfile.chestError(for:)` gives the UI the reason a chest can't be opened.
- Shop UI (`Features/Shop`): flat `ChestIllustration` per tier, odds breakdown, and a reveal (shake + glow, flash, then `RevealOverlay` with the live planet). Reduce Motion skips straight to a crossfade.
- Collection UI: owned planets render live; locked ones are a dark `LockedPlanetSilhouette` with a lock, dimmed name, and visible rarity. Clicking an owned planet offers "Set as focus planet"; the focus planet carries a FOCUS badge.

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
