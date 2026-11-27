# Flappy Bird: Skybound Edition

A neo-arcade Flappy Bird reimagined in Flutter featuring fixed-step screen-independent physics, a pure Dart physics engine, seven atmospheric biomes, fourteen collectible skins, five tactical power-ups, daily & weekly quest challenges, career achievements, and consolidated local persistence across mobile, desktop, and web.

---

## Live Web Demo

Play directly in your browser: [https://zaintahir2025.github.io/flappy-bird/](https://zaintahir2025.github.io/flappy-bird/)

---

## Architecture & Overview

Flappy Bird: Skybound Edition modernizes the classic arcade flight formula with high-fidelity cross-platform graphics, screen-independent physics scaling, procedural world environments, and a comprehensive progression system:

- **Pure Dart Game Engine (`lib/game_engine.dart`)**: Zero Flutter dependencies; encapsulates bird physics, obstacle pylon generation, collectible items, shield absorption, circle-vs-rect collision detection, and dynamic difficulty scaling.
- **Fixed-Step Accumulator Physics**: Deterministic 120 Hz simulation (`step = 1/120s`, clamped to 0.05s) guaranteeing identical flight mechanics across 60 Hz, 90 Hz, 120 Hz, and variable refresh-rate displays.
- **Screen-Independent Scaling**: Standardized reference height of 700 px (`scale = arenaH / 700.0`) applied across all physical constants (gravity, jump velocity, pipe speed, gap sizes, and 11.5 px reference collision hitbox radius).
- **Single Source of Truth (`lib/game_state.dart`)**: Reactive `ChangeNotifier` owning currency, unlocked skins/worlds, active selections, quest challenges, achievements, pilot callsign, and stats.
- **Consolidated Storage (`lib/score_storage.dart`)**: Unified persistence using `SharedPreferencesAsync` with schema versioning (`saveVersion = 1`) across Android, iOS, Windows, macOS, Linux, and Web.
- **High-Performance Rendering**: High-frame-rate game scene rendering via `CustomPainter` with cached gradient Paints/Shaders and `Listenable` repaint notifications, eliminating unnecessary widget tree rebuilds.

---

## Core Features

### 1. Dynamic World Biomes
The game features seven distinct atmospheric environments, each with bespoke color palettes, parallax backgrounds, and custom obstacle rendering:
- **Sunrise Valley** (`sunriseValley`): Default tranquil hills and dawn clouds.
- **Neon City** (`neonCity`): Cyberpunk skyscraper skyline with pulsing neon pylons.
- **Enchanted Forest** (`enchantedForest`): Luminous emerald twilight canopy and fireflies.
- **Frozen Kingdom** (`frozenKingdom`): Glacial subzero peaks, frosty auroras, and crystalline pillars.
- **Cosmic Galaxy** (`cosmicGalaxy`): Deep space nebula, twinkling starfield, and ringed celestial bodies.
- **Volcanic Skies** (`volcanicSkies`): Volcanic magma plumes, embers, and basalt columns.
- **Dreamland** (`dreamland`): Pastel dreamy clouds, starry halos, and mystical pylons.

### 2. Aviary Skin Collection
Fly with 14 collectible bird skins spanning five rarity tiers (Common, Rare, Epic, Legendary, Mythical):
- Procedural wing-flap sinusoidal articulation.
- Dynamic glow auras and GPU color shaders.
- Elastic squash-and-stretch flap animations.
- Custom particle trails (feathers, stardust, fire embers, digital sparks, frost mist, prismatic glow).

### 3. Tactical Power-Ups
In-flight item orbs spawn dynamically to introduce strategic mechanics:
- **Shield**: Grants 1.5s spawn grace period and absorbs lethal obstacle or ground collisions with a deflecting shockwave.
- **Slow-Motion**: Dilates obstacle translation speed by 0.60x (with jump velocity scaled to 0.72x and gravity to 0.65x) for surgical reflex navigation.
- **Gem Magnet**: Automatically pulls surrounding Sky Gems toward the flyer.
- **Ghost Phase**: Grants temporary ethereal intangibility, allowing the flyer to phase cleanly through obstacle pylons.
- **2x Multiplier**: Doubles all Sky Gems collected during its duration.

### 4. Hall of Fame, Missions & Trophies
- **Hall of Fame**: Persistent top-score rankings with custom pilot callsigns and medals (Bronze, Silver, Gold, Platinum).
- **Career Statistics**: Tracks games played, total score, high score, total flaps, and Sky Gems collected.
- **Daily & Weekly Quests**: Deterministic challenge generation utilizing ISO-8601 UTC date keys (`lib/date_keys.dart`) immune to daylight saving time (DST) shifts.
- **Career Achievements**: Exactly 21 milestone trophies across 7 distinct categories (Flight Master, Collector, Explorer, Survival Expert, Combo Master, World Traveller, Legendary Hunter).

---

## Controls

### Desktop and Web
- **Spacebar / Arrow Up / W / Tap**: Flap wings / Start flight / Navigate menus
- **P / Esc**: Toggle pause and resume
- **L**: Open Hall of Fame leaderboard
- **O**: Open Settings dialog
- **T**: Cycle environment biome
- **S**: Cycle active bird skin
- **M**: Toggle audio mute
- **Enter / R**: Restart after game over

### Mobile
- **Single Tap**: Flap wings / Start flight / Navigate menus
- **On-Screen HUD Buttons**: Interactive top control bar to access Aviary Shop, Worlds, Missions, Hall of Fame, and Settings without triggering unintended background flaps.

---

## Getting Started

### Prerequisites
- **Flutter SDK**: Version 3.27.0 or higher (required for `Color.withValues` and `Switch.activeThumbColor`)
- **Dart SDK**: Version 3.6.0 or higher (`<4.0.0`)
- **Git**

### Installation
1. Clone the repository:
   ```bash
   git clone https://github.com/zaintahir2025/flappy-bird.git
   cd flappy-bird
   ```

2. Install dependencies:
   ```bash
   flutter pub get
   ```

3. Verify code quality and test suite (47 tests):
   ```bash
   dart format --output=none --set-exit-if-changed .
   flutter analyze
   flutter test
   ```

### Running the Game
- **Web**:
  ```bash
  flutter run -d chrome
  ```
- **Windows Desktop**:
  ```bash
  flutter run -d windows
  ```
- **Android / iOS Device or Emulator**:
  ```bash
  flutter run
  ```

---

## Release & Deployment Hygiene

### Android Application ID & Release Signing
- **Application ID Note**: The default placeholder application ID is `com.example.flappy_bird`. When deploying to Google Play, update `applicationId` in `android/app/build.gradle.kts` to your verified reverse-domain identifier (e.g. `com.yourcompany.flappybird`).
- **Release Keystore Signing**: `android/app/build.gradle.kts` is configured to read release credentials from `android/key.properties`:
  ```properties
  storePassword=YOUR_KEYSTORE_PASSWORD
  keyPassword=YOUR_KEY_PASSWORD
  keyAlias=YOUR_KEY_ALIAS
  storeFile=path/to/keystore.jks
  ```
  `key.properties` and `*.jks`/`*.keystore` are protected in `.gitignore`. If `key.properties` is absent, the build configuration automatically falls back to debug signing for seamless local development.

### Continuous Integration (CI)
GitHub Actions workflow configured in `.github/workflows/ci.yml`:
- Validates code formatting (`dart format`).
- Executes static analysis (`flutter analyze`).
- Runs all 47 unit, widget, and component tests (`flutter test`).
- Compiles the release web build (`flutter build web --release --base-href /flappy-bird/`).
- Deploys automatically to GitHub Pages on pushes to `main`.

---

## Project Structure

```
lib/
├── audio_manager.dart       # Multi-channel audio engine with AudioPool SFX and deferred BGM
├── barriers.dart            # Biome-aware Aero Pylon obstacles
├── bird.dart                # Visual flyer widget with procedural wing animation & shaders
├── date_keys.dart           # ISO-8601 UTC date and week key helpers (DST immune)
├── feedback.dart            # GameFeedback haptic wrapper conditioned on GameSettings
├── game_engine.dart         # Pure Dart engine (zero Flutter imports): physics, collisions, items
├── game_models.dart         # Domain models: 7 biomes, 14 skins, 5 power-ups, quests, trophies
├── game_scene_painter.dart  # Unified CustomPainter with cached Paints/Shaders and Listenable repaint
├── game_state.dart          # Single source of truth (ChangeNotifier) for player state & unlocks
├── home_page.dart           # Thin view: keyboard focus, HUD overlays, dialog openers
├── leaderboard_dialog.dart  # Hall of Fame and career statistics modal
├── leaderboard_model.dart   # LeaderboardEntry (with title & timestampMs) and PlayerStats
├── main.dart                # Application entrypoint
├── name_input_dialog.dart   # Pilot registration callsign dialog
├── particle_effects.dart    # Frame-rate independent particles, celestial bodies, and stars
├── quests_dialog.dart       # Daily quests, weekly marathons, and trophy category viewer
├── score_storage.dart       # Consolidated persistence using SharedPreferencesAsync (saveVersion = 1)
├── settings_dialog.dart     # Volume sliders, haptics toggle, and pilot configuration
├── skin_shop_dialog.dart    # Aviary skin shop with rarity badges and previews
├── theme_data.dart          # Neo-arcade application styling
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

## License

This project is licensed under the MIT License.
