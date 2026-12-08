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
- Controls are custom SwiftUI (they also render in `ImageRenderer`): `.buttonStyle(.primary | .secondary | .ghost)` (`Design/FlatButtonStyle.swift`), `.toggleStyle(.flat)`, `FlatSlider`, and `FlatSegmentedControl`. Don't use `.borderedProminent`, `.bordered`, `Form`, or other AppKit-backed controls.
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

## Game rules

- **Collectibles** are (planet, variant) pairs: `CollectibleID` in core (25 planets × 6 `PlanetVariant`s = 150). An exact pair is never owned twice; several variants of one planet can be owned at once.
- **Uses**: each owned collectible has `usesRemaining` (common 20, rare 15, epic 12, legendary 10; `PlanetRarity.startingUses`). Only a completed session with it consumes a use; abandoned sessions cost nothing. At 0 it is revoked and can drop again from chests.
- **Multiplier** = `PlanetRarity.multiplier` (1.1 / 1.25 / 1.5 / 2.0) × `PlanetVariant.multiplier`; asteroids = ⌊base(t) × multiplier⌋ (`RewardPolicy.asteroids(forFocusedDuration:multiplier:)`).
- **Starter**: Earth standard (`CollectibleID.starter`) is permanent, unlimited (`usesRemaining == nil`), 1.0×. If the focus collectible is revoked, focus falls back to it.
- A session records its collectible at start (`FocusSession.collectible`); `PlayerProfile.completeSession` settles uses, revocation and rewards and returns the `SessionOutcome`.
- **Discovery**: `discoveredPlanets` keeps every planet ever owned, even after revocation. The Collection hides the name of undiscovered epic/legendary planets ("???") and marks discovered-but-unowned ones "Used up".
- **Chests**: roll a rarity with the tier weights over rarities that still have an unowned collectible, pick a planet of that rarity uniformly among those with unowned variants, then roll a variant by `dropWeight` among its unowned variants. "Collection complete" means all 150 are owned.
- **Migration**: profiles are schema 2 (`collectibles`, `focus`, `discoveredPlanets`). Legacy `ownedPlanets`/`focusPlanet` decode as standard variants with full uses; ids no longer in the catalog are dropped.
- **History**: `SessionHistoryStore` (key `finis.history.v1`) holds `SessionRecord`s. `FocusEngine` appends the record before saving the profile; appends are deduplicated by session id, so a retry after a crash never loses or doubles a session. Month queries take an injected `Calendar`.

## Pages

- **Shop**: opening a chest sets `ShopViewModel.reveal`; `RootView` shows `RevealOverlay` above the whole window. The chest pulses (common 2 … legendary 5) in the tier color, the last pulse and flash in the won rarity color. Click or Escape skips; Reduce Motion crossfades straight to the reveal.
- **Collection**: one card per planet showing its best owned variant; a sheet (`PlanetDetailSheet`) lists all six variants.
- **Galaxy**: one small planet per completed session in the selected month, with month totals. Tiles render a paused `PlanetVisualizer` and only animate on hover.
- **Calendar**: currently a placeholder ("Your calendar will appear here"). Plan: show the user's real calendar via EventKit; future features build on it.
- **Debug menu** (DEBUG builds only, `Features/Debug/DebugTools.swift`): Seed Sample Month, Add 10,000 Asteroids, Use Up Focus Planet (sets uses to 1), Start Test Session (2 min), Reset Progress. Launching with `-FinisSeedSampleMonth YES` seeds too; `-FinisDebugTestSession <seconds>` starts a session of any length. Seeding keeps the asteroid balance.

## Deep Focus (app blocking)

- Screen Time / FamilyControls aren't available to third-party macOS apps, so while a session runs Deep Focus covers every window of a blocked app with a Finis overlay that takes the keyboard. Other apps stay fully usable.
- Core (`FinisCore/DeepFocus`): `DeepFocusSettings` (stored as `AppSettings.deepFocus`: `isEnabled`, `mode` `.blocklist`/`.allowlist`, separate `blocklist` and `allowlist` that both persist, `turnOnDoNotDisturb`), `DeepFocusDefaults` (default lists and the always-allowed system apps), and the pure `DeepFocusPolicy.isBlocked(bundleID:)`. Always-allowed apps (Finder, System Settings, Activity Monitor, loginwindow, Dock, Spotlight, input methods, …, plus the injected host bundle id) are never blocked; nil bundle ids are never blocked; ids compare case-insensitively.
- App (`Platform/DeepFocus`): `AppGuard` observes `FocusViewModel.runningSession` and the settings (`Observations`). While a session runs with Deep Focus on it keeps the set of running blocked apps (refreshed on `didLaunch`/`didTerminate`), and:
  - **Activation:** a blocked app may come to the front (click, Dock, ⌘-Tab); Finis does **not** take activation back (that raised every Finis window, and the tick then dropped the overlay behind the main window). On `didActivateApplicationNotification` (and for the frontmost app at start) its overlays are ordered above its windows and the overlay of its front window becomes key (`makeKey`). Overlays are `.nonactivatingPanel`s with `canBecomeKey`, `becomesKeyOnlyIfNeeded = false`, so they hold keyboard focus while the blocked app stays frontmost; the panel swallows key events and key equivalents (system shortcuts like ⌘-Tab still work). Each tick re-keys the overlay if the active blocked app's front window changed (e.g. a new window). An active blocked app with no on-screen window for 1s is hidden (`hide()` is only this fallback). The blocked app's menu bar stays usable, so menu commands can still reach it.
  - **Click to reveal:** overlays accept the first mouse. A background tap (`BlockedWindowOverlay.reveal`, not the buttons) activates the blocked app with `app.activate(from: frontmostApp, options: .activateAllWindows)`; from an inactive Finis, `activate()` and `activate(from: .current)` fail (cooperative activation), `activate(from:)` with the current front app works. Once its windows are up, the clicked overlay is raised over the app's other windows (`WindowOverlayPresenter.raise`, only when nothing but that app's windows and overlays is in front, so tracking keeps it there). The main window never comes forward in this flow; it does only for "Back to focus", "Give up session", or when Finis itself activates while an overlay is key (then the main window is made key and ordered front).
  - **Overlays:** `BlockedWindows.onScreen(ownedBy:)` reads `CGWindowListCopyWindowInfo(.optionOnScreenOnly)` (layer 0, owner pid, bounds, ≥ 40pt, converted from CG top-left to AppKit coordinates via the primary screen height). `WindowOverlayPresenter` keeps one borderless non-activating `NSPanel` per target window (normal level, `[.fullScreenAuxiliary, .ignoresCycle]`, not `.canJoinAllSpaces`), sets its frame to the window's and orders it with `order(.above, relativeTo: targetWindowNumber)`. It only reorders when a foreign window has slipped between overlay and target (blocked windows and other overlays in between are fine, e.g. child windows stay grouped above their parent). Overlays whose window disappeared from the current Space (closed, minimized, app hidden) are closed; overlays on another Space stay with their window there.
  - **Tracking:** an 8 Hz `Timer` (`.common` run-loop mode) runs only while guarding and blocked apps are running; hide/unhide/Space-change notifications refresh immediately. Session end or give-up removes all overlays at once (Finis comes forward if any were showing).
  - **Content:** `Features/DeepFocus/BlockedWindowOverlay` scales to the window (static starfield, live focus planet only when ≥ 280×300, "‹App› is blocked during your focus session", countdown, "Back to focus", quiet "Give up session"). Give up activates the main window and sets `FocusViewModel.isConfirmingGiveUp`, which presents the shared `giveUpConfirmation` on the Focus page.
- `FocusViewModel` holds a `ProcessInfo` activity while a session runs; without it App Nap delayed the ticker (and session end / overlay removal) by seconds while Finis was in the background.
- Sandbox findings (verified at runtime, ad-hoc signed, App Sandbox on): activation, launch, terminate and hide notifications arrive; `CGWindowListCopyWindowInfo` returns other apps' window numbers, owner pids, layers and bounds without Screen Recording permission; `order(.above, relativeTo:)` with another app's CG window number works across apps and keeps the overlay below unrelated windows in front of the target; when Finis activates, the system raises all its windows (overlays included) and the next tracking tick puts them back; `makeKey()` on a non-activating overlay from an inactive Finis works without a click (AppKit then reports `NSApp.isActive == true` while `frontmostApplication` stays the blocked app, and posts no Finis activation), and another app's activation resigns it; `NSRunningApplication.hide()` hides other apps even though it returns `false`; plain `NSApp.activate()` is only a request, while `activate(from:)` with the blocked app works reliably.
- Logs: `Logger` subsystem `com.rorozee1.finis`, category `DeepFocus`. Guard start/stop, blocked apps and overlay add/remove (with frames) are `.notice`, so `log show` keeps them; reorders are `.info` (`log stream --level info --predicate 'subsystem == "com.rorozee1.finis"'`).
- Testing: DEBUG builds have Debug → Start Test Session (2 min) and the launch argument `-FinisDebugTestSession <seconds>`, both bypassing the duration policy (`FocusEngine.start(duration:enforcesPolicy: false)`). Deep Focus only covers listed apps; browsers are not on the default blocklist (websites are the extension's job).
- Do Not Disturb has no public API: with `turnOnDoNotDisturb`, `FocusShortcuts` runs the user's shortcuts **"Finis Focus On"** at session start and **"Finis Focus Off"** at end or give-up, via `/usr/bin/shortcuts run` (works from the sandbox, headless, no focus stealing, and a missing shortcut comes back as an error instead of a Shortcuts alert). It falls back to `shortcuts://run-shortcut` with `activates = false` only if the tool can't launch; that URL opens the Shortcuts app and, for a missing shortcut, its error alert. Settings explains the setup and has Open Shortcuts / Test.
- UI: Settings → Deep Focus (toggle, `FlatSegmentedControl` mode, active list with icons and "Not installed", Add app… (`NSOpenPanel`), Running app… (pop-up menu), Restore defaults) and Do Not Disturb sections; Settings scrolls (`SettingsContent` is the unscrolled body). The Focus page shows `DeepFocusChip` under Start (toggle + summary) and the same summary ("Deep Focus · blocking N apps") while running.

## Xcode project notes

- `Finis.xcodeproj/project.pbxproj` was hand-written. Keep the `PBXFileReference` for `Finis.app` (the target's `productReference`); without it Xcode builds but cannot launch the app. The shared scheme's `BuildableName` must be `Finis.app`.
- Sources are picked up automatically via `PBXFileSystemSynchronizedRootGroup`; no project edits are needed to add files under `Finis/`.

## Browser extension & sync

- `extension/` is the Finis Focus Chromium extension (Manifest V3, plain ES modules, no dependencies or build step). Pure logic lives in `extension/src/` (`rules.js` builds the `declarativeNetRequest` rules, `domains.js` normalizes input, `state.js` holds `chrome.storage.local` state, `sync.js` is the sync client); `background.js` is the service worker; `popup.*`, `options.*` and `blocked.*` are the pages.
- Test: `node --test extension/test/`. Tests stub `fetch` and storage; keep `src/` modules other than `background.js` free of direct `chrome.*` calls so they stay testable.
- Load unpacked: chrome://extensions → Developer mode → Load unpacked → `extension/`.
- During a session, list edits may only make filtering stricter, and the blocked page has no unblock button.
- The sync server is specified in `sync/openapi.yaml` (flow in `sync/README.md`) but not implemented; it will be written in Go. The app and extension should both follow that contract.
