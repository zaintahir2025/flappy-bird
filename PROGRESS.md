# Migration & Architecture Progress: Flappy Bird Skybound Edition

Checklist of project enhancement phases and completion status.

## Phases

- [x] **Phase 1: Bug fixes**
  - [x] (a) DailyChallenge.generateForDate: fix description and target random mismatch
  - [x] (b) lib/date_keys.dart: weekKey (ISO-8601, UTC) & dayKey, replace duplicates in game_models, score_storage_io, score_storage_web
  - [x] (c) lib/particle_effects.dart: top-level `_rng`, dt-scaled jitter for frame-rate independence
  - [x] (d) lib/feedback.dart: `GameFeedback` wrapping HapticFeedback conditioned on GameSettings, replace direct calls in dialogs & home_page, replace SystemSound.play in skin shop with playHit
  - [x] (e) lib/leaderboard_model.dart: rename LeaderboardEntry.date to `title`, add `timestampMs`, keep backward compatible fromJson, update usages
  - [x] Unit tests for (a) and (b) with year boundaries (Dec 31, Jan 1) and DST change dates
  - [x] Run format, analyze, test

- [x] **Phase 2: Fixed timestep and screen-independent physics**
  - [x] (a) Fixed-step accumulator (step = 1/120s, clamp dt to 0.05, `while (acc >= step) simulate(step)`)
  - [x] (b) Introduce scale (`arenaH / 700.0`) across all pixel physics constants
  - [x] (c) Standardize on 11.5 reference px hitbox radius everywhere
  - [x] Add unit test verifying proportionally identical bird trajectories across different arena heights
  - [x] Run format, analyze, test

- [x] **Phase 3: Extract the engine**
  - [x] Create `lib/game_engine.dart` (pure Dart, zero Flutter imports)
  - [x] Move bird state, pipes, gems, power-ups, timers, circle-vs-rect collision, difficulty curve, and `step(dt)`
  - [x] Refactor `home_page.dart` to thin view feeding input and reading engine state
  - [x] Unit tests for collision, difficulty progression, shield absorption, ghost mode
  - [x] Run format, analyze, test

- [x] **Phase 4: Single source of truth for state**
  - [x] Create `lib/game_state.dart` (`GameState extends ChangeNotifier`)
  - [x] Migrate dialogs (quests, skin shop, world select, settings, leaderboard) to use GameState
  - [x] Remove duplicate local `_gems` state across dialogs
  - [x] Hook mutations to storage and `notifyListeners()`
  - [x] Run format, analyze, test

- [x] **Phase 5: Storage consolidation**
  - [x] Add `shared_preferences` dependency
  - [x] Reimplement `lib/score_storage.dart` as a single file using SharedPreferencesAsync / SharedPreferencesWithCache
  - [x] Add `saveVersion` key
  - [x] Delete `score_storage_io.dart`, `score_storage_stub.dart`, `score_storage_web.dart`
  - [x] Remove unused dependencies (`web`, `path_provider`) if applicable
  - [x] Update tests to use `SharedPreferences.setMockInitialValues`
  - [x] Run format, analyze, test

- [x] **Phase 6: Audio and rendering performance**
  - [x] (a) AudioManager: `@visibleForTesting static bool disabled` flag, preload SFX with AudioPool/AudioCache, BGM deferred until first user tap
  - [x] (b) Rendering: Check setState per tick; move pipes, bird, particles into single CustomPainter with Listenable/ValueNotifier repaint; cache gradient Paints/Shaders by biome; remove legacy `BirdSkin` enum in bird.dart
  - [x] Run format, analyze, test

- [x] **Phase 7: Docs and release hygiene**
  - [x] (a) Update README.md and SKYBOUND_PROJECT_DOCUMENTATION.md with accurate numbers, biomes, power-ups, real achievement count, hitbox radius, fix typos ("Aviary"), correct min Flutter version
  - [x] (b) pubspec.yaml: stable SDK constraint, update flutter_lints to current major, fix new lints
  - [x] (c) Android: applicationId placeholder in README, release signing config in build.gradle reading key.properties (in .gitignore), remove package= from debug/profile manifests
  - [x] (d) .github/workflows/ci.yml: CI workflow for analyze, test, web build, Pages deployment
  - [x] Final suite verification

- [x] **UI Polish & Character Selection Overhaul**
  - [x] Ready / Home Screen: Animated glowing logo badge, live bobbing bird preview, high-impact CTA button, responsive compact layout
  - [x] Aviary / Skin Shop: Resolved `BlendMode.color` alpha-bleed bug across Flutter rendering pipelines, upgraded to 3D Hero Spotlight stage with rarity pedestals, particle trail badges, and 2-column arcade collectible grid with category filters
  - [x] Distinct Character Engine for All 14 Skins: Replaced all shader filter hacks (`BlendMode.srcATop`) and asset-manifest dependency with a unified, high-performance hardware-accelerated vector character engine (`lib/bird_characters.dart`). Every skin possesses:
    - 3D volumetric shaded cartoon plumage body (highlight, primary, shadow) with cream/accent belly, articulated flapping wing, and bold black cartoon outlines.
    - 14 truly distinct, handcrafted character identities with unique headgear, signature eye designs, and custom beaks (Classic: authentic original; Bluebird: aerodynamic crest, aviator eyes, sharp gold beak; Yellowbird: anime sparkle eyes, smiling beak, pink blush cheeks; Golden Champion: VIP aviator sunglasses, 3-point ruby crown; Jungle Bird: multi-banded tropical toucan beak, triple crest; Arctic Bird: crystalline ice horns, subzero diamond cryo eyes; Phoenix: dancing solar fire plumes, molten core eyes; Cyber Bird: neon HUD visor with telemetry laser scanner, titanium data fins; Shadow Bird: dark matter cowl, glowing magenta slit eyes; Galaxy Phoenix: orbiting celestial halo ring, nebula gradient beak; Thunder Bird: jagged lightning crest, hooked raptor beak; Dragon Bird: twin curved horns, sharp white fangs, reptilian slit eyes; Celestial Bird: floating gold halo, 4-point star pupils; Eternal Phoenix: 5-plume solar flare crown, sun-forged ruby beak).
    - 100% consistent across `MyBird` (Aviary grid, hero spotlight, unlock dialog) and `GameScenePainter` (homescreen ready hover & active flight gameplay). Instant hot reload with zero asset-loading fallbacks.
