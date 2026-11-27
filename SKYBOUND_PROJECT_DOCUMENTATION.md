# FLAPPY BIRD: SKYBOUND — ARCHITECTURE & TECHNICAL SPECIFICATION
**Neo-Arcade Cross-Platform Engineering Reference & Mathematical Specification**

---

## 1. Executive Summary & Project Overview

**Flappy Bird: Skybound Edition** is a high-performance, responsive, neo-arcade Flutter title engineered for multiplatform deployment (Android, iOS, Web, Windows, macOS, Linux). While honoring classic gravity-defying arcade roots, *Skybound Edition* modernizes the architecture into a production-grade codebase featuring:

1. **Pure Dart Game Engine (`lib/game_engine.dart`)**: Zero Flutter UI dependencies. Encapsulates physical kinematics, circle-to-AABB collision detection, dynamic difficulty progression, tactical power-ups, and deterministic fixed-timestep execution.
2. **Deterministic 120 Hz Fixed Timestep**: An accumulator game loop (`step = 1/120s`, frame delta clamped to `0.05s`) eliminates frame-rate-dependent physics variations across 60 Hz, 90 Hz, 120 Hz, and variable refresh-rate displays.
3. **Screen-Independent Physics Scaling**: Standardized reference height of 700 px ($S = \text{arenaH} / 700.0$) ensures mathematically identical jump arcs, fall timings, obstacle clearances, and hitboxes across mobile phones, tablets, and widescreen desktop monitors.
4. **Single Source of Truth (`lib/game_state.dart`)**: A central `ChangeNotifier` managing currency, unlocks, quests, achievements, pilot callsigns, settings, and player statistics without local state duplication across modal dialogs.
5. **Unified Storage Layer (`lib/score_storage.dart`)**: Reimplemented as a single, consolidated file powered by `SharedPreferencesAsync` with explicit schema versioning (`saveVersion = 1`), replacing fragmented platform-specific file I/O and web stubs.
6. **High-Performance Canvas Rendering**: Game obstacle pylons, flyer, and particle systems are unified into `GameScenePainter` driven by a dedicated `repaint:` Listenable notifier with cached Paints and Shaders, eliminating costly widget tree rebuilds during active gameplay.
7. **7 Dynamic World Biomes**: Full support for all 7 atmospheric environments: Sunrise Valley (`sunriseValley`), Neon City (`neonCity`), Enchanted Forest (`enchantedForest`), Frozen Kingdom (`frozenKingdom`), Cosmic Galaxy (`cosmicGalaxy`), Volcanic Skies (`volcanicSkies`), and Dreamland (`dreamland`).
8. **5 Tactical In-Flight Power-Ups**: Energy Shield, Slow-Motion Dilator (0.60x speed factor), Magnetic Prism, 2x Multiplier, and Ghost Phase.
9. **Rigorous Test Suite**: 47 automated unit, widget, and component tests ensuring zero regressions across physics, state management, storage, audio, and UI layout.

---

## 2. Codebase Architecture & File Structure

```
lib/
├── audio_manager.dart       # Multi-channel audio engine with AudioPool SFX and web autoplay compliance
├── barriers.dart            # Neo-arcade Aero Pylon visual components
├── bird.dart                # Visual flyer widget with procedural wing animation & shaders
├── date_keys.dart           # ISO-8601 UTC date and week key generation (DST immune)
├── feedback.dart            # GameFeedback wrapper conditioning haptics on GameSettings
├── game_engine.dart         # Pure Dart engine (zero Flutter imports): physics, collisions, items
├── game_models.dart         # Domain models: 7 biomes, 14 skins, 5 power-ups, quests, trophies
├── game_scene_painter.dart  # Unified CustomPainter with cached Paints/Shaders and Listenable repaint
├── game_state.dart          # Single source of truth (ChangeNotifier) for player state & unlocks
├── home_page.dart           # Thin view: keyboard input routing, HUD overlays, dialog openers
├── leaderboard_dialog.dart  # Hall of Fame and pilot statistics modal
├── leaderboard_model.dart   # LeaderboardEntry (with title & timestampMs) and PlayerStats models
├── main.dart                # Application entrypoint
├── name_input_dialog.dart   # Pilot registration callsign dialog
├── particle_effects.dart    # Frame-rate independent particles, celestial bodies, and starfields
├── quests_dialog.dart       # Daily quests, weekly marathons, and trophy category viewer
├── score_storage.dart       # Consolidated persistence using SharedPreferencesAsync (saveVersion = 1)
├── settings_dialog.dart     # Volume sliders, haptics toggle, and pilot configuration
├── skin_shop_dialog.dart    # Aviary skin shop with rarity badges and previews
├── theme_data.dart          # Application theme and color constants
└── world_select_dialog.dart # 7-world planetary biome selector and unlock screen

test/
├── game_engine_test.dart    # Pure Dart tests: collision math, difficulty scaling, shield, ghost
├── game_state_test.dart     # GameState mutation, unlock validation, and listener tests
├── phase1_test.dart         # ISO-8601 week keys, date keys, challenge targets, leaderboard model
├── phase2_test.dart         # Fixed timestep and screen-independent trajectory ratio tests
├── score_storage_test.dart  # Consolidated SharedPreferencesAsync persistence & saveVersion tests
└── widget_test.dart         # End-to-end component, HUD, keyboard, and responsiveness tests
```

---

## 3. Mathematical Foundations & Game Physics

### 3.1 Fixed Timestep Simulation & Screen-Independent Scaling
Incoming display frame delta time is clamped to prevent tunneling during background stalls:

$$\Delta t_{\text{clamped}} = \min(\Delta t_{\text{frame}}, 0.050\text{ s})$$

The simulation executes in discrete 120 Hz increments ($h = 1/120\text{ s}$):

$$\text{while } (\text{accumulator} \ge h) \quad \text{simulate}(h); \quad \text{accumulator} \leftarrow \text{accumulator} - h$$

All spatial parameters scale linearly with viewport arena height relative to the 700 px reference:

$$S = \frac{\text{arenaH}}{700.0}$$

- **Flap Jump Impulse**: $v_{\text{flap}} = -330.0 \times S\text{ px/s}$
- **Base Gravity**: $g = 820.0 \times S\text{ px/s}^2$
- **Terminal Fall Speed**: $v_{\max} = 440.0 \times S\text{ px/s}$
- **Base Pipe Velocity**: $v_{\text{pipe}} = 140.0 \times S\text{ px/s}$
- **Standard Collision Hitbox Radius**: $r_{\text{hitbox}} = 11.5 \times S\text{ px}$
- **Visual Bird Size**: $64.0 \times S\text{ px}$
- **Pipe Width**: $68.0 \times S\text{ px}$
- **Magnet Radius**: $160.0 \times S\text{ px}$

### 3.2 Dynamic Difficulty Curve
As the player's score $k$ increases, physical parameters scale progressively to create an escalating skill ceiling:

$$v_{\text{pipe}}(k) = v_{\text{pipe}} \cdot \min\left(1.55, 1.0 + \frac{k}{55.0} \times 0.55\right)$$

$$g(k) = g \cdot \min\left(1.35, 1.0 + \frac{k}{60.0} \times 0.35\right)$$

$$v_{\text{flap}}(k) = v_{\text{flap}} \cdot \min\left(1.22, 1.0 + \frac{k}{70.0} \times 0.22\right)$$

The vertical pipe gap contracts dynamically from 180 px down to a tight 130 px:

$$\text{gapHeight}(k) = \max\left(130.0 \times S, \left(180.0 - \frac{k}{45.0} \times 40.0\right) \times S\right)$$

### 3.3 Collision Detection Mathematics

#### A. Circle vs. Axis-Aligned Bounding Box (AABB)
Obstacle collision detection tests the circular flyer hitbox against rectangular Aero Pylons. For a barrier bounding box $R = [x_{\min}, x_{\max}] \times [y_{\min}, y_{\max}]$ and bird center $(x_b, y_b)$:

$$P_x = \operatorname{clamp}(x_b, x_{\min}, x_{\max})$$
$$P_y = \operatorname{clamp}(y_b, y_{\min}, y_{\max})$$

$$d^2 = (x_b - P_x)^2 + (y_b - P_y)^2$$

A collision occurs if and only if:

$$d^2 < r_{\text{hitbox}}^2$$

- **Ghost Mode**: If Ghost Phase is active ($\tau_{\text{ghost}} > 0$), pylon barrier collisions are bypassed completely.
- **Shield Deflection**: If Shield is active ($\tau_{\text{shield}} > 0$), collision triggers shield deflection, emits an energy shockwave, plays the shield sound effect, and awards 0.4s of post-hit invulnerability.
- **Spawn Grace Window**: Launching into active flight grants 1.5 seconds of spawn grace period (`shieldInvulnerableTime = 1.5`).

#### B. Collectible Gem & Power-Up Radius Check
For collectible item orbs centered at $(x_c, y_c)$ with collection radius $r_{\text{item}} = 12.0 \times S$:

$$D = \sqrt{(x_b - x_c)^2 + (y_b - y_c)^2}$$

Collection triggers when $D < r_{\text{hitbox}} + r_{\text{item}}$.

---

## 4. State Management & Reactive Data Flow

`GameState` (`lib/game_state.dart`) serves as the single source of truth for persistent player state:
- **Currency & Unlocks**: Manages `gems`, `unlockedSkins`, `unlockedWorlds`, `activeSkinId`, and `activeWorldId`.
- **Missions & Quests**: Evaluates daily quests and weekly marathons via UTC ISO-8601 keys (`lib/date_keys.dart`).
- **Trophies**: Tracks exactly 21 achievements across 7 categories.
- **Settings & Profile**: Manages volume levels, haptic preferences, and pilot callsign.
- Every state mutation persists immediately to `score_storage.dart` and broadcasts through `notifyListeners()`.
- Dialogs (`WorldSelectDialog`, `SkinShopDialog`, `QuestsDialog`, `SettingsDialog`, `LeaderboardDialog`) directly receive `GameState`, eliminating duplicate local state copies and verbose callback chains.

---

## 5. Storage Layer Consolidation (`lib/score_storage.dart`)

All platform-specific persistence files (`score_storage_io.dart`, `score_storage_stub.dart`, `score_storage_web.dart`) have been consolidated into a single unified implementation:
- **Backend Engine**: Built on `SharedPreferencesAsync` across mobile, desktop, and web platforms.
- **Schema Versioning**: Includes a persistent `saveVersion` key (`flappy_save_version: 1`) to support future data migrations.
- **Test Compatibility**: Integrates seamlessly with `SharedPreferences.setMockInitialValues` for in-memory testing without disk I/O.
- **Removed Obsolete Dependencies**: Eliminated `package:web` and `package:path_provider` dependencies.

---

## 6. Audio Architecture & Web Autoplay Policy

`AudioManager` (`lib/audio_manager.dart`) provides zero-latency multi-channel audio:
- **Test Bypass**: Uses a `@visibleForTesting static bool disabled` flag in place of runtime type inspection.
- **Preloaded SFX**: Pre-allocates `AudioPool` instances using `AudioCache` for all 10 sound effects (`flap`, `score`, `gem`, `combo`, `hit`, `gameover`, `click`, `powerup`, `shield`, `unlock`), eliminating per-call initialization overhead.
- **Web Autoplay Compliance**: Defers BGM initiation until the first user interaction (`notifyUserTap()`), preventing browser console warnings and autoplay policy blocks.

---

## 7. Build, Signing & CI/CD Specification

### 7.1 Android Release Signing Configuration
- **Application ID Placeholder**: Default application ID is `com.example.flappy_bird`. To release on Google Play, update `applicationId` in `android/app/build.gradle.kts`.
- **Release Signing**: `android/app/build.gradle.kts` reads release keystore parameters from `android/key.properties`:
  ```properties
  storePassword=YOUR_KEYSTORE_PASSWORD
  keyPassword=YOUR_KEY_PASSWORD
  keyAlias=YOUR_KEY_ALIAS
  storeFile=path/to/keystore.jks
  ```
  `key.properties` and keystore binaries are excluded from version control via `.gitignore`. If `key.properties` is absent, the build automatically falls back to debug signing.
- **Manifest Hygiene**: Removed legacy `package=` attributes from `android/app/src/debug/AndroidManifest.xml` and `android/app/src/profile/AndroidManifest.xml`.

### 7.2 GitHub Actions CI Pipeline (`.github/workflows/ci.yml`)
- Triggered on push and pull requests to `main`.
- Validates code formatting via `dart format --set-exit-if-changed .`.
- Runs static analysis via `flutter analyze`.
- Executes all 47 unit, widget, and component tests via `flutter test`.
- Compiles the release web application (`flutter build web --release --base-href /flappy-bird/`).
- Deploys automatically to GitHub Pages on merges to `main`.

---

## 8. Requirements & Version Compatibility

- **Flutter SDK**: 3.27.0 or higher (required for `Color.withValues` and `Switch.activeThumbColor`)
- **Dart SDK**: 3.6.0 or higher (`>=3.6.0 <4.0.0`)
- **Dependencies**: `audioplayers: ^6.8.1`, `cupertino_icons: ^1.0.2`, `shared_preferences: ^2.5.6`
- **Dev Dependencies**: `flutter_lints: ^6.0.0`, `flutter_test`
- **Architecture Constraints**: Zero Flame, Riverpod, or Bloc dependencies.
