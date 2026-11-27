// Standard math library for trigonometry, randomness, and clamps
import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

// Core Flutter UI and layout widgets
import 'package:flutter/material.dart';

// Ticker class for screen-synchronized 60-120 FPS game loops
import 'package:flutter/scheduler.dart';

// Hardware keyboard handling, system sounds, and haptic feedback
import 'package:flutter/services.dart';

// Multi-channel audio engine
import 'audio_manager.dart';

import 'bird_face_asset.dart';
import 'feedback.dart';

// Game models for worlds, 14 birds, quests, achievements, power-ups, and settings
import 'game_models.dart';

// Modal dialogs
import 'leaderboard_dialog.dart';
import 'leaderboard_model.dart';
import 'name_input_dialog.dart';
import 'particle_effects.dart';
import 'quests_dialog.dart';
import 'settings_dialog.dart';
import 'skin_shop_dialog.dart';
import 'world_select_dialog.dart';

import 'game_engine.dart';
import 'game_scene_painter.dart';
import 'game_state.dart';

/// Master game widget hosting the physics engine, render stack, and user controls.
class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  // Screen-synchronized VSYNC game loop ticker
  late final Ticker _ticker;
  Duration _lastElapsed = Duration.zero;

  // Keyboard capture focus node for desktop/web
  final FocusNode _focusNode = FocusNode();

  // Rendering repaint notifier and cached Paints/Shaders
  final ValueNotifier<int> _renderNotifier = ValueNotifier<int>(0);
  final BiomePaintCache _paintCache = BiomePaintCache();
  ui.Image? _birdSpriteImage;
  final Map<BirdSkinId, ui.Image> _skinSpriteImages = {};

  // Pure Dart physics & game engine
  late final GameEngine _engine;

  // Viewport dimensions
  double _arenaWidth = 400.0;
  double _skyHeight = 560.0;
  double _arenaHeight = 700.0;

  // Engine state delegations
  GameStatus get _status => _engine.status;
  int get _score => _engine.score;
  int get _streak => _engine.streak;
  int get _gemsThisGame => _engine.gemsThisGame;
  int get _gemPickupsThisGame => _engine.gemPickupsThisGame;
  int get _flapsThisGame => _engine.flapsThisGame;
  bool get _isNewHighScore => _engine.isNewHighScore;
  int get _bestScore => _gameState.bestScore;

  double get _birdX => _engine.birdX;
  double get _birdY => _engine.birdY;
  double get _worldTime => _engine.worldTime;
  double get _screenShakeIntensity => _engine.screenShakeIntensity;
  double get _worldIntroTimer => _engine.worldIntroTimer;
  set _worldIntroTimer(double val) => _engine.worldIntroTimer = val;

  double get _scale => _engine.scale;
  double get _pipeWidth => _engine.pipeWidth;
  double get _currentPipeSpeed => _engine.currentPipeSpeed;

  List<PipePair> get _pipes => _engine.pipes;
  List<FloatingGem> get _gems => _engine.gems;
  List<PowerUpItem> get _powerUpItems => _engine.powerUpItems;
  List<ActivePowerUp> get _activePowerUps => _engine.activePowerUps;

  bool get _is2xMultiplier => _engine.is2xMultiplier;

  DateTime? get _gameOverTime => _engine.gameOverTime;

  // Single source of truth for persistent player state
  late final GameState _gameState;

  // View & HUD effects
  double _gemCounterScale = 1.0;
  double _scoreScale = 1.0;

  // Sound enabled state
  bool _soundEnabled = true;

  // GameState delegations
  int get _totalGems => _gameState.gems;
  String get _activeSkinId => _gameState.activeSkinId;
  String get _activeWorldId => _gameState.activeWorldId;
  List<LeaderboardEntry> get _leaderboard => _gameState.leaderboard;
  PlayerStats get _playerStats => _gameState.stats;
  String get _pilotName => _gameState.pilotName;
  bool get _hasConfiguredName => _gameState.hasConfiguredName;
  GameSettings get _settings => _gameState.settings;
  bool _recordSubmittedThisRound = false;

  // In-flight achievement unlock notification
  String? _unlockedToastMessage;
  double _toastTimer = 0.0;

  // Modal safety flag to freeze ticker when dialogs are open
  bool _isModalOpen = false;

  // Timers
  Timer? _gameOverSfxTimer;
  Timer? _callSignTimer;

  // Collectibles and Particles
  final Random _random = Random();
  final List<FloatingPopupText> _floatingTexts = [];
  final List<FlapRing> _flapRings = [];
  final List<Particle> _particles = [];
  final List<AmbientParticle> _ambientParticles = [];
  late final List<NightStar> _stars;

  // Scrolling parallax offsets
  double _groundScroll = 0.0;
  double _cloudScroll = 0.0;
  double _mountainScroll = 0.0;

  @override
  void initState() {
    super.initState();
    _stars = NightStar.generate(45);
    _gameState = GameState();
    _gameState.addListener(() {
      if (mounted) setState(() {});
    });
    _initEngine();
    _loadAllData();
    _loadBirdImage();
    getFlappyFaceOverlay().then((_) {
      if (mounted) _renderNotifier.value++;
    });
    AudioManager.instance.init();

    _ticker = createTicker(_onTick);
    _ticker.start();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focusNode.requestFocus();
      }
    });
  }

  void _initEngine() {
    _engine = GameEngine();

    _engine.onScore = (pts, score, streak) {
      _scoreScale = 1.35;
      if (_soundEnabled) {
        AudioManager.instance.playScore();
        SystemSound.play(SystemSoundType.click);
      }
      _triggerHaptic(HapticFeedbackType.light);
      _burstSparkles(_birdX + 20, _birdY, _currentSkinConfig.particleColor);
      _updateMissionProgress(scoreAdd: pts, streakVal: streak);
    };

    _engine.onGemCollected = (gemVal, x, y) {
      _gameState.addGems(gemVal);
      _scoreScale = 1.38;
      _gemCounterScale = 1.45;
      if (_soundEnabled) {
        AudioManager.instance.playGem();
        SystemSound.play(SystemSoundType.click);
      }
      _triggerHaptic(HapticFeedbackType.medium);
      _burstSparkles(x, y, const Color(0xFFFFD700));

      final popupText =
          _is2xMultiplier ? '+$gemVal GEMS (2X)!' : '+$gemVal GEMS!';
      _floatingTexts.add(
        FloatingPopupText(
          x: x,
          y: y - 14,
          text: popupText,
          color: const Color(0xFFFFD54F),
        ),
      );

      _updateMissionProgress(gemsAdd: gemVal);
    };

    _engine.onPowerUpActivated = (type) {
      final data = PowerUpData.of(type);
      if (_soundEnabled) {
        AudioManager.instance.playPowerUp();
      }
      _triggerHaptic(HapticFeedbackType.light);
      _floatingTexts.add(
        FloatingPopupText(
          x: _birdX + 20,
          y: _birdY - 28,
          text: data.label,
          color: data.color,
        ),
      );
      _burstSparkles(_birdX, _birdY, data.color);
      _updateMissionProgress(powerUpAdd: 1);
    };

    _engine.onShieldDeflected = (x, y) {
      if (_soundEnabled) AudioManager.instance.playShield();
      _triggerHaptic(HapticFeedbackType.medium);
      _burstSparkles(x, y, const Color(0xFF00E5FF));
      _floatingTexts.add(
        FloatingPopupText(
          x: x,
          y: y - 20,
          text: 'SHIELD DEFLECTED!',
          color: const Color(0xFF00E5FF),
        ),
      );
    };

    _engine.onGameOver = () {
      _gameOverSfxTimer?.cancel();
      _callSignTimer?.cancel();
      AudioManager.instance.stopBgm();
      if (_soundEnabled) {
        AudioManager.instance.playHit();
        _gameOverSfxTimer = Timer(const Duration(milliseconds: 220), () {
          if (mounted && _status == GameStatus.gameOver && _soundEnabled) {
            AudioManager.instance.playGameOver();
          }
        });
        SystemSound.play(SystemSoundType.alert);
      }

      _triggerHaptic(HapticFeedbackType.heavy);
      _burstSparkles(_birdX, _birdY, const Color(0xFFFF5252));

      final newStats = _playerStats.copyWith(
        gamesPlayed: _playerStats.gamesPlayed + 1,
        totalFlaps: _playerStats.totalFlaps + _flapsThisGame,
        totalScore: _playerStats.totalScore + _score,
        bestScore: max(_playerStats.bestScore, _bestScore),
        totalGemsCollected: _playerStats.totalGemsCollected + _gemsThisGame,
      );
      _gameState.updatePlayerStats(newStats);

      _recordSubmittedThisRound = false;

      if (_score > 0 && _isHighScoreQualified(_score)) {
        _submitScoreToLeaderboard(_pilotName);
      }
    };

    _engine.onFlap = (x, y) {
      _flapRings.add(
        FlapRing(
          x: x,
          y: y,
          color: _currentSkinConfig.particleColor,
        ),
      );

      final skin = _currentSkinConfig;
      for (int i = 0; i < 5; i++) {
        final angle = pi * 0.5 + (_random.nextDouble() - 0.5) * 1.2;
        final speed = 60.0 + _random.nextDouble() * 120.0;
        _particles.add(
          Particle(
            x: x - 12,
            y: y + 6,
            vx: cos(angle) * speed,
            vy: sin(angle) * speed,
            size: 2.5 + _random.nextDouble() * 2.5,
            color: skin.particleColor,
            trailType: skin.trailType,
          ),
        );
      }

      if (_soundEnabled) {
        AudioManager.instance.playFlap();
        SystemSound.play(SystemSoundType.click);
      }
      _triggerHaptic(HapticFeedbackType.selection);
      _updateMissionProgress(flapsAdd: 1);
    };

    _engine.onComboMilestone = (streak, message) {
      if (_soundEnabled) AudioManager.instance.playCombo();
      final Color col = streak == 3
          ? const Color(0xFF00E5FF)
          : streak == 5
              ? const Color(0xFFFF9100)
              : const Color(0xFFFFD700);
      _floatingTexts.add(
        FloatingPopupText(
          x: _birdX + 30,
          y: _birdY - 26,
          text: message,
          color: col,
        ),
      );
    };

    _engine.onHighScore = (newBest) {
      _gameState.saveBestScore(newBest);
    };
  }

  @override
  void reassemble() {
    super.reassemble();
    _loadBirdImage();
    getFlappyFaceOverlay().then((_) {
      if (mounted) _renderNotifier.value++;
    });
  }

  @override
  void dispose() {
    _gameOverSfxTimer?.cancel();
    _callSignTimer?.cancel();
    _ticker.dispose();
    _focusNode.dispose();
    _renderNotifier.dispose();
    _gameState.dispose();
    AudioManager.instance.dispose();
    super.dispose();
  }

  static final Map<BirdSkinId, (Color primary, Color highlight)> _skinPalettes =
      {
    BirdSkinId.classic: (const Color(0xFFFEC400), const Color(0xFFFFE0B2)),
    BirdSkinId.bluebird: (const Color(0xFF1E88E5), const Color(0xFF90CAF9)),
    BirdSkinId.yellowbird: (const Color(0xFFFFD600), const Color(0xFFFFF59D)),
    BirdSkinId.golden: (const Color(0xFFFFB300), const Color(0xFFFFE082)),
    BirdSkinId.jungle: (const Color(0xFF43A047), const Color(0xFFA5D6A7)),
    BirdSkinId.arctic: (const Color(0xFF00B0FF), const Color(0xFFE1F5FE)),
    BirdSkinId.phoenix: (const Color(0xFFFF3D00), const Color(0xFFFFAB91)),
    BirdSkinId.cyber: (const Color(0xFF00E5FF), const Color(0xFF84FFFF)),
    BirdSkinId.shadow: (const Color(0xFF311B92), const Color(0xFF7E57C2)),
    BirdSkinId.galaxyPhoenix: (
      const Color(0xFF8E24AA),
      const Color(0xFFE1BEE7)
    ),
    BirdSkinId.thunderBird: (const Color(0xFFFF6F00), const Color(0xFFFFF59D)),
    BirdSkinId.dragonBird: (const Color(0xFFC62828), const Color(0xFFFF8A80)),
    BirdSkinId.celestialBird: (
      const Color(0xFFB2EBF2),
      const Color(0xFFFFFFFF)
    ),
    BirdSkinId.eternalPhoenix: (
      const Color(0xFFFF6D00),
      const Color(0xFFFFE082)
    ),
  };

  Future<void> _loadBirdImage() async {
    try {
      await getFlappyFaceOverlay();
      final data = await rootBundle.load('images/flappybg.png');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      _birdSpriteImage = frame.image;
      _skinSpriteImages[BirdSkinId.classic] = frame.image;

      await _loadAllSkinSprites(frame.image);
    } catch (_) {}
    _renderNotifier.value++;
  }

  Future<void> _loadAllSkinSprites(ui.Image masterImage) async {
    for (final skin in BirdSkinConfig.all) {
      if (skin.id == BirdSkinId.classic) continue;
      try {
        final data = await rootBundle.load(skin.assetPath);
        final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
        final frame = await codec.getNextFrame();
        _skinSpriteImages[skin.id] = frame.image;
      } catch (_) {
        // Fallback: generate in memory from masterImage
        final palette = _skinPalettes[skin.id];
        if (palette != null) {
          final generated = await _generateSkinSpriteInMemory(
              masterImage, palette.$1, palette.$2);
          if (generated != null) {
            _skinSpriteImages[skin.id] = generated;
          }
        }
      }
    }
    _renderNotifier.value++;
  }

  Future<ui.Image?> _generateSkinSpriteInMemory(
    ui.Image source,
    Color primary,
    Color highlight,
  ) async {
    try {
      final byteData =
          await source.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (byteData == null) return null;
      final bytes = Uint8List.fromList(byteData.buffer.asUint8List());
      final width = source.width;
      final height = source.height;

      final pr = (primary.toARGB32() >> 16) & 0xFF;
      final pg = (primary.toARGB32() >> 8) & 0xFF;
      final pb = primary.toARGB32() & 0xFF;

      final hr = (highlight.toARGB32() >> 16) & 0xFF;
      final hg = (highlight.toARGB32() >> 8) & 0xFF;
      final hb = highlight.toARGB32() & 0xFF;

      for (int y = 0; y < height; y++) {
        for (int x = 0; x < width; x++) {
          final index = (y * width + x) * 4;
          final a = bytes[index + 3];
          if (a < 25) continue;

          final r = bytes[index];
          final g = bytes[index + 1];
          final b = bytes[index + 2];

          // 1. Beak / Lips: 100% UNTOUCHED (Orange upper lip, red lower lip, black mouth lines)
          final isBeak = (r > 50 && g < 70 && b < 70 && y >= height * 0.45) ||
              (r > 150 && g <= 165 && (r - g) > 35) ||
              (r > 120 && g <= 170 && b < 80 && y >= height * 0.45);
          if (isBeak) continue;

          // 2. Eye & Neutral protection (black outline, white sclera, cyan gleam, white belly)
          final diffRG = (r - g).abs();
          final diffGB = (g - b).abs();
          final diffRB = (r - b).abs();
          final maxDiff = diffRG > diffGB
              ? (diffRG > diffRB ? diffRG : diffRB)
              : (diffGB > diffRB ? diffGB : diffRB);
          if (maxDiff < 35) continue;
          if (g > 140 && b > 140 && b > r + 15) continue; // Cyan gleam

          // 3. Yellow plumage recoloring
          final isYellowHighlight =
              (r >= 215 && g >= 170 && b >= 75 && b <= 225);
          final isYellowBase = (r >= 185 && g >= 150 && b < 75);

          if (isYellowHighlight) {
            bytes[index] = hr;
            bytes[index + 1] = hg;
            bytes[index + 2] = hb;
          } else if (isYellowBase) {
            bytes[index] = pr;
            bytes[index + 1] = pg;
            bytes[index + 2] = pb;
          }
        }
      }

      final completer = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        bytes,
        width,
        height,
        ui.PixelFormat.rgba8888,
        completer.complete,
      );
      return await completer.future;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadAllData() async {
    await _gameState.loadAllData();
    _engine.bestScore = _gameState.bestScore;
    _soundEnabled = !AudioManager.instance.isMuted;
    if (mounted) setState(() {});
  }

  WorldBiomeData get _currentWorldData => _gameState.currentWorldData;
  BirdSkinConfig get _currentSkinConfig => _gameState.currentSkinConfig;
  BirdSkinConfig? get _nextLockedSkin => _gameState.nextLockedSkin;

  void _triggerHaptic(HapticFeedbackType type) {
    switch (type) {
      case HapticFeedbackType.light:
        GameFeedback.light();
        break;
      case HapticFeedbackType.medium:
        GameFeedback.medium();
        break;
      case HapticFeedbackType.heavy:
        GameFeedback.heavy();
        break;
      case HapticFeedbackType.selection:
        GameFeedback.selection();
        break;
    }
  }

  void _cycleWorld() {
    const allWorlds = WorldBiomeData.all;
    final currentIndex = allWorlds.indexWhere((w) => w.id == _activeWorldId);
    final nextWorld = allWorlds[(currentIndex + 1) % allWorlds.length];

    _gameState.setActiveWorld(nextWorld.id);
    _worldIntroTimer = 2.2;
    _initPipes(_skyHeight, _arenaWidth);

    AudioManager.instance.playClick();
    _triggerHaptic(HapticFeedbackType.selection);
  }

  void _cycleSkin() {
    const allSkins = BirdSkinConfig.all;
    final currentIndex = allSkins.indexWhere((s) => s.id.name == _activeSkinId);
    final nextSkin = allSkins[(currentIndex + 1) % allSkins.length];

    _gameState.setActiveSkin(nextSkin.id.name);

    AudioManager.instance.playClick();
    _triggerHaptic(HapticFeedbackType.selection);
  }

  void _toggleSound() {
    AudioManager.instance.toggleMute();
    final bool active = !AudioManager.instance.isMuted;
    setState(() {
      _soundEnabled = active;
    });

    if (active) {
      AudioManager.instance.playClick();
      SystemSound.play(SystemSoundType.click);
      if (_status == GameStatus.playing) {
        AudioManager.instance.playBgm();
      }
    } else {
      AudioManager.instance.stopBgm();
    }
    _triggerHaptic(HapticFeedbackType.selection);
  }

  void _initPipes(double skyH, double arenaW) {
    _floatingTexts.clear();
    _engine.initPipes();

    _ambientParticles.clear();
    _ambientParticles.addAll(
      AmbientParticle.generateForWorld(_currentWorldData.biome, arenaW, skyH),
    );
  }

  static const double _fixedStep = 1.0 / 120.0;
  double _physicsAccumulator = 0.0;

  void _onTick(Duration elapsed) {
    if (_lastElapsed == Duration.zero) {
      _lastElapsed = elapsed;
      return;
    }

    final double frameDt =
        ((elapsed - _lastElapsed).inMicroseconds / 1000000.0).clamp(0.0, 0.05);
    _lastElapsed = elapsed;

    if (!mounted || _status == GameStatus.paused || _isModalOpen) return;

    _physicsAccumulator += frameDt;
    while (_physicsAccumulator >= _fixedStep) {
      _simulate(_fixedStep);
      _physicsAccumulator -= _fixedStep;
    }

    _renderNotifier.value++;
    if (_status != GameStatus.playing ||
        _worldIntroTimer > 0 ||
        _toastTimer > 0 ||
        _scoreScale > 1.0 ||
        _gemCounterScale > 1.0) {
      setState(() {});
    }
  }

  void _simulate(double dt) {
    _engine.step(dt);

    if (_toastTimer > 0) {
      _toastTimer -= dt;
      if (_toastTimer <= 0) {
        _unlockedToastMessage = null;
      }
    }

    // Prune visual particles & floating texts
    _flapRings.removeWhere((ring) => !ring.update(dt));
    _particles.removeWhere((p) => !p.update(dt));
    _floatingTexts.removeWhere((t) => !t.update(dt));

    for (final ap in _ambientParticles) {
      ap.update(dt, _arenaWidth, _skyHeight);
    }

    if (_status != GameStatus.gameOver) {
      _groundScroll = (_groundScroll + _currentPipeSpeed * dt) % 24.0;
      _cloudScroll = (_cloudScroll + 20.0 * dt) % 360.0;
      _mountainScroll = (_mountainScroll + 35.0 * dt) % 720.0;
    }

    if (_scoreScale > 1.0) {
      _scoreScale = (_scoreScale - dt * 2.0).clamp(1.0, 1.4);
    }
    if (_gemCounterScale > 1.0) {
      _gemCounterScale = (_gemCounterScale - dt * 2.5).clamp(1.0, 1.5);
    }
  }

  bool _isHighScoreQualified(int score) {
    if (_leaderboard.length < 10) return true;
    return score > _leaderboard.last.score;
  }

  void _showCallSignPrompt() {
    _showModalSafe(
      (context) => NameInputDialog(
        score: _score,
        initialName: _pilotName,
        onSubmit: (name) {
          _submitScoreToLeaderboard(name);
        },
      ),
    );
  }

  void _submitScoreToLeaderboard(String name) {
    final medal = _getMedalString(_score);
    final entry = LeaderboardEntry(
      name: name,
      score: _score,
      title: 'Today',
      timestampMs: DateTime.now().millisecondsSinceEpoch,
      medal: medal,
      skin: _activeSkinId,
    );

    _recordSubmittedThisRound = true;
    _gameState.submitLeaderboardScore(entry);

    if (_soundEnabled) {
      AudioManager.instance.playCombo();
    }
    _triggerHaptic(HapticFeedbackType.heavy);
    _burstSparkles(_birdX, _birdY, const Color(0xFFFFD700));
  }

  String _getMedalString(int score) {
    if (score >= 40) return 'Platinum';
    if (score >= 25) return 'Gold';
    if (score >= 10) return 'Silver';
    if (score >= 3) return 'Bronze';
    return 'None';
  }

  void _jump() {
    _engine.jump();
  }

  void _burstSparkles(double x, double y, Color color) {
    for (int i = 0; i < 16; i++) {
      final angle = _random.nextDouble() * 2 * pi;
      final speed = 80.0 + _random.nextDouble() * 160.0;
      _particles.add(
        Particle(
          x: x,
          y: y,
          vx: cos(angle) * speed,
          vy: sin(angle) * speed,
          size: 2.0 + _random.nextDouble() * 3.5,
          color: color,
        ),
      );
    }
  }

  void _updateMissionProgress({
    int scoreAdd = 0,
    int gemsAdd = 0,
    int flapsAdd = 0,
    int powerUpAdd = 0,
    int streakVal = 0,
  }) {
    _gameState.updateMissionProgress(
      scoreAdd: scoreAdd,
      gemsAdd: gemsAdd,
      flapsAdd: flapsAdd,
      powerUpAdd: powerUpAdd,
      streakVal: streakVal,
      currentScore: _score,
      onAchievementUnlocked: (a) => _showAchievementToast(a),
    );
  }

  void _showAchievementToast(Achievement achievement) {
    if (_soundEnabled) AudioManager.instance.playUnlock();
    _triggerHaptic(HapticFeedbackType.heavy);
    setState(() {
      _unlockedToastMessage =
          '🏆 UNLOCKED: ${achievement.title} (+${achievement.rewardGems} Gems)';
      _toastTimer = 3.5;
    });
  }

  void _startGameplay() {
    _engine.start();
    if (_soundEnabled) {
      AudioManager.instance.playBgm();
    }
  }

  void _showInitialNamePrompt() {
    _showModalSafe(
      (context) => NameInputDialog(
        score: 0,
        initialName: _pilotName == 'PILOT' ? '' : _pilotName,
        title: 'PILOT REGISTRATION',
        subtitle: 'Enter your call-sign before your first takeoff!',
        confirmButtonText: 'START FLYING',
        onSubmit: (name) async {
          final trimmed = name.trim().isEmpty ? 'PILOT' : name.trim();
          await _gameState.setPilotName(trimmed);
          if (mounted && _status == GameStatus.ready) {
            _startGameplay();
          }
        },
        onSkip: () async {
          await _gameState.setPilotName('PILOT');
          if (mounted && _status == GameStatus.ready) {
            _startGameplay();
          }
        },
      ),
    );
  }

  void _handleUserInput() {
    AudioManager.instance.notifyUserTap();
    switch (_status) {
      case GameStatus.ready:
        if (!_hasConfiguredName) {
          _showInitialNamePrompt();
          return;
        }
        _startGameplay();
        break;

      case GameStatus.playing:
        _jump();
        break;

      case GameStatus.paused:
        _togglePause();
        break;

      case GameStatus.gameOver:
        if (_gameOverTime != null &&
            DateTime.now().difference(_gameOverTime!).inMilliseconds < 450) {
          return;
        }
        _restartGame();
        break;
    }
  }

  void _restartGame() {
    _gameOverSfxTimer?.cancel();
    _callSignTimer?.cancel();
    _physicsAccumulator = 0.0;
    AudioManager.instance.stopBgm();
    AudioManager.instance.playClick();
    setState(() {
      _engine.restart();
      _gemCounterScale = 1.0;
      _flapRings.clear();
      _particles.clear();
      _floatingTexts.clear();
      _initPipes(_skyHeight, _arenaWidth);
    });
  }

  void _togglePause() {
    if (_status == GameStatus.playing) {
      setState(() {
        _engine.pause();
      });
      _physicsAccumulator = 0.0;
      AudioManager.instance.pauseBgm();
      AudioManager.instance.playClick();
      _triggerHaptic(HapticFeedbackType.light);
    } else if (_status == GameStatus.paused) {
      setState(() {
        _engine.resume();
        _lastElapsed = Duration.zero;
        _physicsAccumulator = 0.0;
      });
      if (_soundEnabled) {
        AudioManager.instance.resumeBgm();
      }
      AudioManager.instance.playClick();
      _triggerHaptic(HapticFeedbackType.light);
    }
  }

  // Safe modal dialog runner: freezes game ticker and prevents background pipe scrolling
  Future<void> _showModalSafe(WidgetBuilder builder) async {
    final wasPlaying = _status == GameStatus.playing;
    if (wasPlaying) {
      setState(() {
        _engine.pause();
      });
      AudioManager.instance.pauseBgm();
    }
    _isModalOpen = true;
    _lastElapsed = Duration.zero;
    _physicsAccumulator = 0.0;

    await showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: builder,
    );

    _isModalOpen = false;
    _lastElapsed = Duration.zero;
  }

  // Dialog openers
  Future<void> _openWorldsDialog() async {
    AudioManager.instance.playClick();
    _triggerHaptic(HapticFeedbackType.selection);
    final previousWorld = _activeWorldId;
    await _showModalSafe(
      (ctx) => WorldSelectDialog(
        gameState: _gameState,
      ),
    );
    if (_activeWorldId != previousWorld) {
      _worldIntroTimer = 2.5;
      _initPipes(_skyHeight, _arenaWidth);
    }
  }

  void _openAviaryDialog() {
    AudioManager.instance.playClick();
    _triggerHaptic(HapticFeedbackType.selection);
    _showModalSafe(
      (ctx) => SkinShopDialog(
        gameState: _gameState,
      ),
    );
  }

  void _openQuestsDialog() {
    AudioManager.instance.playClick();
    _triggerHaptic(HapticFeedbackType.selection);
    _showModalSafe(
      (ctx) => QuestsDialog(
        gameState: _gameState,
      ),
    );
  }

  void _openLeaderboard() {
    AudioManager.instance.playClick();
    _triggerHaptic(HapticFeedbackType.selection);
    _showModalSafe(
      (context) => LeaderboardDialog(
        gameState: _gameState,
      ),
    );
  }

  Future<void> _openSettingsDialog() async {
    AudioManager.instance.playClick();
    _triggerHaptic(HapticFeedbackType.selection);
    await _showModalSafe(
      (ctx) => SettingsDialog(
        gameState: _gameState,
      ),
    );
    GameFeedback.hapticsEnabled = _settings.isHapticsEnabled;
  }

  @override
  Widget build(BuildContext context) {
    final worldData = _currentWorldData;
    final skinConfig = _currentSkinConfig;

    return Scaffold(
      backgroundColor: const Color(0xFF14181D),
      body: Focus(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: (node, event) {
          if (event is KeyDownEvent) {
            final key = event.logicalKey;
            if (key == LogicalKeyboardKey.space ||
                key == LogicalKeyboardKey.arrowUp ||
                key == LogicalKeyboardKey.keyW) {
              _handleUserInput();
              return KeyEventResult.handled;
            } else if (key == LogicalKeyboardKey.keyP ||
                key == LogicalKeyboardKey.escape) {
              _togglePause();
              return KeyEventResult.handled;
            } else if (key == LogicalKeyboardKey.keyO) {
              _openSettingsDialog();
              return KeyEventResult.handled;
            } else if (key == LogicalKeyboardKey.keyL) {
              _openLeaderboard();
              return KeyEventResult.handled;
            } else if (key == LogicalKeyboardKey.keyT) {
              _cycleWorld();
              return KeyEventResult.handled;
            } else if (key == LogicalKeyboardKey.keyS) {
              _cycleSkin();
              return KeyEventResult.handled;
            } else if (key == LogicalKeyboardKey.keyM) {
              _toggleSound();
              return KeyEventResult.handled;
            } else if (key == LogicalKeyboardKey.enter ||
                key == LogicalKeyboardKey.keyR) {
              if (_status == GameStatus.gameOver) {
                _restartGame();
                return KeyEventResult.handled;
              }
            }
          }
          return KeyEventResult.ignored;
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final double availableWidth = constraints.maxWidth;
            final double availableHeight = constraints.maxHeight;

            final mediaQuery = MediaQuery.of(context);
            final double topPadding = mediaQuery.padding.top;
            final double bottomPadding = mediaQuery.padding.bottom;

            final bool isLargeScreen = availableWidth > 520.0;
            final double arenaW = isLargeScreen ? 420.0 : availableWidth;
            final double arenaH = isLargeScreen
                ? min(availableHeight - 32.0, max(580.0, arenaW * 1.78))
                : availableHeight;

            final double scale = arenaH / 700.0;
            final double groundH =
                (arenaH * 0.16).clamp(70.0 * scale, 130.0 * scale) +
                    (isLargeScreen ? 0.0 : bottomPadding);
            final double skyH = arenaH - groundH;

            if (_arenaWidth != arenaW ||
                _skyHeight != skyH ||
                _arenaHeight != arenaH) {
              _arenaWidth = arenaW;
              _skyHeight = skyH;
              _arenaHeight = arenaH;
              _engine.setDimensions(arenaW: arenaW, arenaH: arenaH, skyH: skyH);

              if (_status == GameStatus.ready || _pipes.isEmpty) {
                _initPipes(skyH, arenaW);
              }
            } else if (_pipes.isEmpty) {
              _initPipes(skyH, arenaW);
            }

            final double shakeOffsetX = _screenShakeIntensity > 0
                ? (_random.nextDouble() - 0.5) * _screenShakeIntensity
                : 0.0;
            final double shakeOffsetY = _screenShakeIntensity > 0
                ? (_random.nextDouble() - 0.5) * _screenShakeIntensity
                : 0.0;

            return Container(
              color: const Color(0xFF14181D),
              child: Center(
                child: Transform.translate(
                  offset: Offset(shakeOffsetX, shakeOffsetY),
                  child: Container(
                    width: arenaW,
                    height: arenaH,
                    clipBehavior: Clip.hardEdge,
                    decoration: BoxDecoration(
                      color: Colors.black,
                      borderRadius:
                          BorderRadius.circular(isLargeScreen ? 20.0 : 0.0),
                      border: isLargeScreen
                          ? Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                              width: 2.0,
                            )
                          : null,
                      boxShadow: isLargeScreen
                          ? [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.7),
                                blurRadius: 36,
                                spreadRadius: 6,
                                offset: const Offset(0, 14),
                              ),
                              BoxShadow(
                                color: worldData.pipePrimary
                                    .withValues(alpha: 0.2),
                                blurRadius: 20,
                                spreadRadius: 1,
                              ),
                            ]
                          : null,
                    ),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _handleUserInput,
                      child: Stack(
                        children: [
                          // 1. Dynamic World Sky & Parallax Landscape
                          Positioned(
                            top: 0,
                            left: 0,
                            right: 0,
                            height: skyH,
                            child: RepaintBoundary(
                              child: _buildSky(worldData),
                            ),
                          ),

                          // 2. High-performance unified GameScenePainter (Pipes, Collectibles, Particles, and Flyer)
                          Positioned.fill(
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: GameScenePainter(
                                  repaint: _renderNotifier,
                                  engine: _engine,
                                  worldData: worldData,
                                  skinConfig: skinConfig,
                                  scale: _scale,
                                  skyH: skyH,
                                  pipeWidth: _pipeWidth,
                                  birdImage: _birdSpriteImage,
                                  skinImages: _skinSpriteImages,
                                  flapRings: _flapRings,
                                  particles: _particles,
                                  gems: _gems,
                                  powerUps: _powerUpItems,
                                  ambientParticles: _ambientParticles,
                                  floatingTexts: _floatingTexts,
                                  paintCache: _paintCache,
                                ),
                              ),
                            ),
                          ),

                          // 5. World Ground
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            height: groundH,
                            child: RepaintBoundary(
                              child: _buildGround(
                                arenaW,
                                groundH,
                                worldData,
                                bottomPadding:
                                    isLargeScreen ? 0.0 : bottomPadding,
                              ),
                            ),
                          ),

                          // 6. In-Game Live Score HUD & Power-Up Counters
                          if (_status == GameStatus.playing ||
                              _status == GameStatus.paused)
                            Positioned(
                              top: isLargeScreen
                                  ? 60
                                  : max(58.0, topPadding + 46.0),
                              left: 0,
                              right: 0,
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Transform.scale(
                                      scale: _scoreScale,
                                      child: Text(
                                        '$_score',
                                        style: const TextStyle(
                                          fontSize: 52,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 2,
                                          color: Colors.white,
                                          shadows: [
                                            Shadow(
                                                offset: Offset(-2, -2),
                                                color: Colors.black),
                                            Shadow(
                                                offset: Offset(2, -2),
                                                color: Colors.black),
                                            Shadow(
                                                offset: Offset(2, 2),
                                                color: Colors.black),
                                            Shadow(
                                                offset: Offset(-2, 2),
                                                color: Colors.black),
                                            Shadow(
                                                offset: Offset(0, 4),
                                                blurRadius: 6,
                                                color: Colors.black45),
                                          ],
                                        ),
                                      ),
                                    ),
                                    // In-flight Live Gem Counter
                                    Transform.scale(
                                      scale: _gemCounterScale,
                                      child: Container(
                                        margin: const EdgeInsets.only(top: 4),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.70),
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border: Border.all(
                                            color: const Color(0xFFFFD700)
                                                .withValues(alpha: 0.8),
                                            width: 1.2,
                                          ),
                                          boxShadow: const [
                                            BoxShadow(
                                              color: Color(0x55FFD700),
                                              blurRadius: 8,
                                              spreadRadius: 1,
                                            ),
                                          ],
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.diamond_rounded,
                                                color: Color(0xFFFFD700),
                                                size: 14),
                                            const SizedBox(width: 4),
                                            Text(
                                              '+$_gemsThisGame',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w900,
                                                color: Color(0xFFFFD700),
                                                letterSpacing: 0.6,
                                              ),
                                            ),
                                            if (_is2xMultiplier) ...[
                                              const SizedBox(width: 5),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 4,
                                                        vertical: 1),
                                                decoration: BoxDecoration(
                                                  color:
                                                      const Color(0xFFFF9100),
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: const Text(
                                                  '2X',
                                                  style: TextStyle(
                                                    fontSize: 9,
                                                    fontWeight: FontWeight.w900,
                                                    color: Colors.black,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (_streak > 1) ...[
                                      const SizedBox(height: 4),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.65),
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          border: Border.all(
                                            color: const Color(0xFFFFD54F),
                                            width: 1.2,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(Icons.bolt_rounded,
                                                color: Color(0xFFFFD54F),
                                                size: 14),
                                            const SizedBox(width: 4),
                                            Text(
                                              'STREAK: $_streak',
                                              style: const TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.w900,
                                                color: Color(0xFFFFD54F),
                                                letterSpacing: 1.0,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                    if (_activePowerUps.isNotEmpty) ...[
                                      const SizedBox(height: 6),
                                      Wrap(
                                        spacing: 6,
                                        children: _activePowerUps.map((p) {
                                          final data = PowerUpData.of(p.type);
                                          return Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 8, vertical: 3),
                                            decoration: BoxDecoration(
                                              color: Colors.black87,
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                              border: Border.all(
                                                  color: data.color,
                                                  width: 1.2),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(data.icon,
                                                    color: data.color,
                                                    size: 12),
                                                const SizedBox(width: 4),
                                                Text(
                                                  '${p.remainingSeconds.toStringAsFixed(1)}s',
                                                  style: TextStyle(
                                                    color: data.color,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w900,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          );
                                        }).toList(),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),

                          // 7. World Intro Banner
                          if (_worldIntroTimer > 0)
                            Positioned(
                              top: isLargeScreen
                                  ? 64
                                  : max(60.0, topPadding + 50.0),
                              left: 20,
                              right: 20,
                              child: _buildWorldIntroBanner(worldData),
                            ),

                          // 8. In-Flight Achievement Unlock Toast
                          if (_unlockedToastMessage != null)
                            Positioned(
                              top: isLargeScreen
                                  ? 14
                                  : max(12.0, topPadding + 4.0),
                              left: 20,
                              right: 20,
                              child: _buildAchievementToast(),
                            ),

                          // 9. State Overlays
                          if (_status == GameStatus.ready)
                            _buildReadyOverlay(worldData),
                          if (_status == GameStatus.paused)
                            _buildPausedOverlay(),
                          if (_status == GameStatus.gameOver)
                            _buildGameOverOverlay(),

                          // 10. Top Bar HUD (Interactive during ready and playing)
                          Positioned(
                            top: isLargeScreen
                                ? 14
                                : max(12.0, topPadding + 4.0),
                            left: 12,
                            right: 12,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap:
                                  () {}, // Absorb taps so HUD touches NEVER trigger background flaps
                              child: _buildTopControlBar(worldData, skinConfig),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // --- TOP HUD BAR ---
  Widget _buildTopControlBar(
      WorldBiomeData worldData, BirdSkinConfig skinConfig) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        // Left side: Hall of Fame & Settings
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildHudIconButton(
              icon: Icons.emoji_events_rounded,
              tooltip: 'Hall of Fame (L)',
              color: const Color(0xFFFFB300),
              onTap: _openLeaderboard,
            ),
            const SizedBox(width: 4),
            _buildHudIconButton(
              icon: Icons.settings_rounded,
              tooltip: 'Settings (O)',
              color: Colors.white70,
              onTap: _openSettingsDialog,
            ),
          ],
        ),

        // Center: Interactive Sky Gems Wallet Pill
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Material(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                onTap: _openAviaryDialog,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border:
                        Border.all(color: const Color(0xFFFFD700), width: 1.2),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33FFD700),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.diamond_rounded,
                          color: Color(0xFFFFD700), size: 15),
                      const SizedBox(width: 4),
                      Text(
                        '$_totalGems GEMS',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 11,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),

        // Right side: Controls (Pause/Sound) + Skin Picker + World Picker
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_status == GameStatus.playing ||
                _status == GameStatus.paused) ...[
              _buildHudIconButton(
                icon: _status == GameStatus.paused
                    ? Icons.play_arrow_rounded
                    : Icons.pause_rounded,
                tooltip:
                    _status == GameStatus.paused ? 'Resume (P)' : 'Pause (P)',
                color: Colors.white,
                onTap: _togglePause,
              ),
              const SizedBox(width: 4),
              _buildHudIconButton(
                icon: _soundEnabled
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
                tooltip: _soundEnabled ? 'Mute Audio (M)' : 'Unmute Audio (M)',
                color: _soundEnabled ? Colors.white : Colors.white54,
                onTap: _toggleSound,
              ),
              const SizedBox(width: 4),
            ] else ...[
              _buildHudIconButton(
                icon: _soundEnabled
                    ? Icons.volume_up_rounded
                    : Icons.volume_off_rounded,
                tooltip: _soundEnabled ? 'Mute Audio (M)' : 'Unmute Audio (M)',
                color: _soundEnabled ? Colors.white : Colors.white54,
                onTap: _toggleSound,
              ),
              const SizedBox(width: 4),
            ],
            _buildHudIconButton(
              icon: skinConfig.icon,
              tooltip: 'Skin: ${skinConfig.name} (S)',
              color: skinConfig.particleColor,
              onTap: _openAviaryDialog,
            ),
            const SizedBox(width: 4),
            _buildHudIconButton(
              icon: worldData.icon,
              tooltip: 'Theme: ${worldData.name} (T)',
              color: Colors.white,
              onTap: _openWorldsDialog,
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHudIconButton({
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.black.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Icon(icon, color: color, size: 22),
          ),
        ),
      ),
    );
  }

  // --- SKY & GROUND ---
  Widget _buildSky(WorldBiomeData worldData) {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: worldData.skyGradient,
        ),
      ),
      child: Stack(
        children: [
          // Twinkling procedural stars for cosmic, neon city, and dreamland skies
          if (worldData.biome == WorldBiome.cosmicGalaxy ||
              worldData.biome == WorldBiome.neonCity ||
              worldData.biome == WorldBiome.dreamland)
            Positioned.fill(
              child: CustomPaint(
                painter: _StarPainter(stars: _stars, time: _worldTime),
              ),
            ),
          Positioned.fill(
            child: CustomPaint(
              painter: WorldCelestialPainter(
                  biome: worldData.biome, time: _worldTime),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: ParallaxMountainPainter(
                scrollOffset: _mountainScroll,
                biome: worldData.biome,
                mountainColor:
                    Color.lerp(worldData.pipeSecondary, Colors.black, 0.45)!
                        .withValues(alpha: 0.32),
                ridgeColor:
                    Color.lerp(worldData.pipePrimary, Colors.black, 0.30)!
                        .withValues(alpha: 0.22),
              ),
            ),
          ),
          ClipRect(
            child: CustomPaint(
              painter: _CloudPainter(
                offset: _cloudScroll,
                cloudColor: worldData.cloudColor,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGround(
    double arenaW,
    double groundH,
    WorldBiomeData worldData, {
    double bottomPadding = 0.0,
  }) {
    return Column(
      children: [
        Container(
          height: 16,
          decoration: BoxDecoration(
            color: worldData.grassColor,
            border: Border(
              top: BorderSide(
                color: Color.lerp(worldData.grassColor, Colors.white, 0.35)!,
                width: 2.0,
              ),
              bottom: BorderSide(color: worldData.grassBorder, width: 2.0),
            ),
          ),
        ),
        Expanded(
          child: Container(
            color: worldData.soilColor,
            padding: EdgeInsets.only(bottom: bottomPadding),
            child: ClipRect(
              child: CustomPaint(
                painter: _GroundStripePainter(
                  offset: _groundScroll,
                  stripeColor: worldData.stripeColor,
                  grassColor: worldData.grassColor,
                  grassBorder: worldData.grassBorder,
                ),
                size: Size(arenaW, groundH - 16),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildWorldIntroBanner(WorldBiomeData worldData) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 300),
      opacity: (_worldIntroTimer / 2.0).clamp(0.0, 1.0),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          constraints: const BoxConstraints(maxWidth: 300),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.82),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: worldData.pipePrimary, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: worldData.pipePrimary.withValues(alpha: 0.4),
                blurRadius: 16,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(worldData.icon, color: worldData.pipePrimary, size: 18),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      worldData.name.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.0,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      worldData.subtitle,
                      style: TextStyle(
                        color: worldData.pipePrimary,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAchievementToast() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFFD700), width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x66FFD700),
            blurRadius: 18,
          ),
        ],
      ),
      child: Text(
        _unlockedToastMessage ?? '',
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }

  // --- READY OVERLAY ---
  Widget _buildReadyOverlay(WorldBiomeData worldData) {
    return Positioned.fill(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Colors.black.withValues(alpha: 0.28),
              Colors.transparent,
              Colors.transparent,
              Colors.black.withValues(alpha: 0.45),
            ],
            stops: const [0.0, 0.20, 0.68, 1.0],
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxHeight < 560.0;
            if (isCompact) {
              return Center(
                child: SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  padding:
                      const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(height: 6),
                      _buildReadyTitle(isCompact: true),
                      const SizedBox(height: 10),
                      _buildEquippedBirdBadge(),
                      const SizedBox(height: 10),
                      _buildReadyCta(),
                      const SizedBox(height: 10),
                      _buildReadyBottomRow(),
                      const SizedBox(height: 6),
                    ],
                  ),
                ),
              );
            }
            return Column(
              children: [
                const Spacer(flex: 2),
                _buildReadyTitle(),
                const Spacer(flex: 3),
                // Bird floats in the open space above this badge
                _buildEquippedBirdBadge(),
                const SizedBox(height: 12),
                _buildReadyCta(),
                const Spacer(flex: 3),
                _buildReadyBottomRow(),
                const SizedBox(height: 14),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildReadyTitle({bool isCompact = false}) {
    final floatY = isCompact ? 0.0 : sin(_worldTime * 2.8) * 3.5;
    return Transform.translate(
      offset: Offset(0, floatY),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: isCompact ? 18 : 24,
              vertical: isCompact ? 6 : 9,
            ),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFFFB74D),
                  Color(0xFFFF9800),
                  Color(0xFFE65100),
                ],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white, width: 3.5),
              boxShadow: [
                const BoxShadow(
                  color: Color(0xFFBF360C),
                  offset: Offset(0, 4),
                  blurRadius: 0,
                ),
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.45),
                  offset: const Offset(0, 8),
                  blurRadius: 16,
                ),
              ],
            ),
            child: Text(
              'FLAPPY BIRD',
              style: TextStyle(
                fontSize: isCompact ? 24 : 32,
                fontWeight: FontWeight.w900,
                letterSpacing: 2.8,
                color: Colors.white,
                shadows: const [
                  Shadow(
                    color: Colors.black45,
                    offset: Offset(0, 2),
                    blurRadius: 4,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.7),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: const Color(0xFFFFD54F).withValues(alpha: 0.8),
                width: 1.0,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFD54F).withValues(alpha: 0.25),
                  blurRadius: 8,
                ),
              ],
            ),
            child: const FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.star_rounded, color: Color(0xFFFFD54F), size: 11),
                  SizedBox(width: 3),
                  Text(
                    'NEO ARCADE • SKYBOUND EXPANSION',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                      color: Color(0xFFFFD54F),
                    ),
                  ),
                  SizedBox(width: 3),
                  Icon(Icons.star_rounded, color: Color(0xFFFFD54F), size: 11),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEquippedBirdBadge() {
    final skin = _currentSkinConfig;
    final rarityData = BirdRarityData.all[skin.rarity]!;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _openAviaryDialog,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.70),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: rarityData.color.withValues(alpha: 0.85),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: rarityData.color.withValues(alpha: 0.3),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
            const BoxShadow(
              color: Colors.black45,
              blurRadius: 6,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: rarityData.color,
                  boxShadow: [
                    BoxShadow(
                      color: rarityData.color,
                      blurRadius: 5,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 7),
              Text(
                skin.name.toUpperCase(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: rarityData.badgeBackground,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: rarityData.badgeBorder.withValues(alpha: 0.7),
                    width: 0.8,
                  ),
                ),
                child: Text(
                  rarityData.label,
                  style: TextStyle(
                    color: rarityData.color,
                    fontWeight: FontWeight.w900,
                    fontSize: 8.5,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              const SizedBox(width: 5),
              const Icon(
                Icons.palette_outlined,
                color: Colors.white70,
                size: 13,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildReadyCta() {
    final pulse = 1.0 + 0.035 * sin(_worldTime * 4.5);

    return Transform.scale(
      scale: pulse,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _handleUserInput,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF00E676),
                Color(0xFF00C853),
              ],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.white, width: 2.5),
            boxShadow: [
              const BoxShadow(
                color: Color(0xFF1B5E20),
                offset: Offset(0, 4),
                blurRadius: 0,
              ),
              BoxShadow(
                color: const Color(0xFF00E676).withValues(alpha: 0.55),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
              const BoxShadow(
                color: Colors.black45,
                blurRadius: 8,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                  ),
                  child: const Icon(
                    Icons.play_arrow_rounded,
                    color: Color(0xFF00C853),
                    size: 16,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'TAP OR PRESS SPACE TO FLY',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.1,
                    color: Colors.white,
                    shadows: [
                      Shadow(
                        color: Colors.black38,
                        offset: Offset(0, 1.5),
                        blurRadius: 3,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildReadyBottomRow() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. Stats row: Best Score & Sky Gems
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 6,
          children: [
            if (_bestScore > 0)
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white24, width: 1.2),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.star_rounded,
                        color: Color(0xFFFFD54F), size: 17),
                    const SizedBox(width: 5),
                    Text(
                      'BEST SCORE: $_bestScore',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.65),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFFFFD700).withValues(alpha: 0.6),
                  width: 1.2,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.diamond_rounded,
                      color: Color(0xFFFFD700), size: 17),
                  const SizedBox(width: 5),
                  Text(
                    'SKY GEMS: $_totalGems',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                      color: Color(0xFFFFD700),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // 2. Arcade Action Dock
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            _buildArcadeDockButton(
              label: 'AVIARY',
              icon: Icons.palette_rounded,
              gradientColors: const [Color(0xFFFF7043), Color(0xFFD84315)],
              onTap: _openAviaryDialog,
            ),
            _buildArcadeDockButton(
              label: 'WORLDS',
              icon: Icons.public_rounded,
              gradientColors: const [Color(0xFF29B6F6), Color(0xFF0277BD)],
              onTap: _openWorldsDialog,
            ),
            _buildArcadeDockButton(
              label: 'MISSIONS',
              icon: Icons.stars_rounded,
              gradientColors: const [Color(0xFF26A69A), Color(0xFF00695C)],
              onTap: _openQuestsDialog,
            ),
            _buildArcadeDockButton(
              label: 'LEADERBOARD',
              icon: Icons.emoji_events_rounded,
              gradientColors: const [Color(0xFFFFA726), Color(0xFFEF6C00)],
              onTap: _openLeaderboard,
            ),
          ],
        ),
        const SizedBox(height: 8),

        // 3. Subtle desktop keyboard shortcuts
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 4,
          children: [
            _buildKeyBadge('[SPACE] Fly'),
            _buildKeyBadge('[S] Aviary'),
            _buildKeyBadge('[T] Worlds'),
            _buildKeyBadge('[L] Ranks'),
            _buildKeyBadge('[P] Pause'),
          ],
        ),
      ],
    );
  }

  Widget _buildArcadeDockButton({
    required String label,
    required IconData icon,
    required List<Color> gradientColors,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          AudioManager.instance.playClick();
          _triggerHaptic(HapticFeedbackType.selection);
          onTap();
        },
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: gradientColors,
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: Colors.white.withValues(alpha: 0.8), width: 1.5),
            boxShadow: [
              BoxShadow(
                color: gradientColors.last.withValues(alpha: 0.5),
                offset: const Offset(0, 3),
                blurRadius: 0,
              ),
              const BoxShadow(
                color: Colors.black38,
                offset: Offset(0, 4),
                blurRadius: 6,
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Colors.white, size: 15),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                  color: Colors.white,
                  shadows: [
                    Shadow(
                      color: Colors.black45,
                      offset: Offset(0, 1),
                      blurRadius: 2,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildKeyBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white12, width: 0.8),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 9,
          color: Colors.white60,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
        ),
      ),
    );
  }

  // --- PAUSED OVERLAY ---
  Widget _buildPausedOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.70),
        child: Center(
          child: SingleChildScrollView(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF1E2630),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFF00E5FF), width: 2.5),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black87,
                    blurRadius: 24,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'GAME PAUSED',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            const Text('SCORE',
                                style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.white70,
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text('$_score',
                                style: const TextStyle(
                                    fontSize: 18,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w900)),
                          ],
                        ),
                        Container(width: 1, height: 26, color: Colors.white12),
                        Column(
                          children: [
                            const Text('RUN GEMS',
                                style: TextStyle(
                                    fontSize: 10,
                                    color: Color(0xFFFFD700),
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                const Icon(Icons.diamond_rounded,
                                    size: 14, color: Color(0xFFFFD700)),
                                const SizedBox(width: 3),
                                Text('+$_gemsThisGame',
                                    style: const TextStyle(
                                        fontSize: 18,
                                        color: Color(0xFFFFD700),
                                        fontWeight: FontWeight.w900)),
                              ],
                            ),
                          ],
                        ),
                        Container(width: 1, height: 26, color: Colors.white12),
                        Column(
                          children: [
                            const Text('WALLET',
                                style: TextStyle(
                                    fontSize: 10,
                                    color: Color(0xFF38BDF8),
                                    fontWeight: FontWeight.bold)),
                            const SizedBox(height: 2),
                            Text('$_totalGems',
                                style: const TextStyle(
                                    fontSize: 18,
                                    color: Color(0xFF38BDF8),
                                    fontWeight: FontWeight.w900)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                    onPressed: _togglePause,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('RESUME',
                        style: TextStyle(fontWeight: FontWeight.w900)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4CAF50),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(180, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _openLeaderboard,
                    icon: const Icon(Icons.emoji_events_rounded),
                    label: const Text('LEADERBOARD',
                        style: TextStyle(fontWeight: FontWeight.w900)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFF09030),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(180, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    onPressed: _openSettingsDialog,
                    icon: const Icon(Icons.settings_rounded),
                    label: const Text('SETTINGS',
                        style: TextStyle(fontWeight: FontWeight.w900)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF607D8B),
                      foregroundColor: Colors.white,
                      minimumSize: const Size(180, 44),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _restartGame,
                    child: const Text('RESTART TO READY',
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.white70)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // --- GAME OVER OVERLAY ---
  Widget _buildGameOverOverlay() {
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.65),
        child: Center(
          child: SingleChildScrollView(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              decoration: BoxDecoration(
                color: const Color(0xFF1E2630),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFFF5252), width: 2.5),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black87,
                    blurRadius: 24,
                    offset: Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'GAME OVER',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 2,
                      color: Color(0xFFFF5252),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Scoreboard inner card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFF141920),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white12, width: 1.5),
                    ),
                    child: Column(
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceAround,
                          children: [
                            Column(
                              children: [
                                const Text(
                                  'MEDAL',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: Colors.white70,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                _buildMedalBadge(_score),
                              ],
                            ),
                            Container(
                                width: 1.5, height: 50, color: Colors.white12),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Row(
                                  children: [
                                    const Text('SCORE: ',
                                        style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white70)),
                                    Text('$_score',
                                        style: const TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white)),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Row(
                                  children: [
                                    if (_isNewHighScore)
                                      Container(
                                        margin: const EdgeInsets.only(right: 6),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 5, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: Colors.red,
                                          borderRadius:
                                              BorderRadius.circular(4),
                                        ),
                                        child: const Text('NEW',
                                            style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w900,
                                                color: Colors.white)),
                                      ),
                                    const Text('BEST: ',
                                        style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.white70)),
                                    Text('$_bestScore',
                                        style: const TextStyle(
                                            fontSize: 22,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white)),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                        if (_recordSubmittedThisRound) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1B3B22),
                              borderRadius: BorderRadius.circular(6),
                              border:
                                  Border.all(color: const Color(0xFF4CAF50)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.check_circle_rounded,
                                    color: Color(0xFF4CAF50), size: 16),
                                const SizedBox(width: 6),
                                Text(
                                  'Score recorded for pilot $_pilotName!',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF81C784),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 8),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1E2630),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: const Color(0xFFFFD700)
                                  .withValues(alpha: 0.4),
                              width: 1.2,
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.diamond_rounded,
                                            color: Color(0xFFFFD700), size: 16),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            _gemsThisGame > 0
                                                ? '+$_gemsThisGame Gems'
                                                : '0 Gems',
                                            style: const TextStyle(
                                              color: Color(0xFFFFD700),
                                              fontWeight: FontWeight.w900,
                                              fontSize: 13,
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(color: Colors.white24),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Text(
                                          'Wallet: ',
                                          style: TextStyle(
                                            color: Colors.white70,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const Icon(Icons.diamond_rounded,
                                            color: Color(0xFFFFD700), size: 12),
                                        const SizedBox(width: 2),
                                        Text(
                                          '$_totalGems',
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              if (_gemPickupsThisGame > 0) ...[
                                const SizedBox(height: 4),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    '$_gemPickupsThisGame crystal${_gemPickupsThisGame == 1 ? '' : 's'} collected in this flight',
                                    style: TextStyle(
                                      color:
                                          Colors.white.withValues(alpha: 0.6),
                                      fontSize: 10,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ),
                              ],
                              if (_nextLockedSkin != null) ...[
                                const SizedBox(height: 8),
                                const Divider(color: Colors.white12, height: 1),
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Icon(_nextLockedSkin!.icon,
                                        size: 14,
                                        color: _nextLockedSkin!.particleColor),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Next: ${_nextLockedSkin!.name}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    Text(
                                      '$_totalGems / ${_nextLockedSkin!.gemCost} 💎',
                                      style: TextStyle(
                                        color: _totalGems >=
                                                _nextLockedSkin!.gemCost
                                            ? const Color(0xFF4CAF50)
                                            : const Color(0xFFFFD700),
                                        fontSize: 11,
                                        fontWeight: FontWeight.w900,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(3),
                                  child: LinearProgressIndicator(
                                    value:
                                        (_totalGems / _nextLockedSkin!.gemCost)
                                            .clamp(0.0, 1.0),
                                    minHeight: 4,
                                    backgroundColor: Colors.white12,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      _totalGems >= _nextLockedSkin!.gemCost
                                          ? const Color(0xFF4CAF50)
                                          : const Color(0xFFFFD700),
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Action Buttons
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: _restartGame,
                          icon: const Icon(Icons.replay_rounded),
                          label: const Text(
                            'PLAY AGAIN',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF4CAF50),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton.icon(
                        onPressed: _openLeaderboard,
                        icon: const Icon(Icons.emoji_events_rounded, size: 18),
                        label: const Text(
                          'RANKS',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w900),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFF09030),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  if (!_recordSubmittedThisRound && _score > 0)
                    TextButton.icon(
                      onPressed: _showCallSignPrompt,
                      icon: const Icon(Icons.edit_note_rounded, size: 18),
                      label: Text(
                        'Record Call-Sign [$_pilotName]',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFFFB300),
                        ),
                      ),
                    )
                  else
                    const Text(
                      'or press Space to restart',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.white54,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMedalBadge(int score) {
    Color medalColor;
    String label;

    if (score >= 40) {
      medalColor = const Color(0xFFE5E4E2);
      label = 'PLATINUM';
    } else if (score >= 25) {
      medalColor = const Color(0xFFFFD700);
      label = 'GOLD';
    } else if (score >= 10) {
      medalColor = const Color(0xFFC0C0C0);
      label = 'SILVER';
    } else if (score >= 3) {
      medalColor = const Color(0xFFCD7F32);
      label = 'BRONZE';
    } else {
      return Container(
        width: 44,
        height: 44,
        decoration:
            BoxDecoration(shape: BoxShape.circle, color: Colors.grey.shade800),
        child: const Icon(Icons.lock_outline, size: 22, color: Colors.white54),
      );
    }

    return Tooltip(
      message: label,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: medalColor,
          border: Border.all(color: Colors.white, width: 2.5),
          boxShadow: const [
            BoxShadow(
                color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
          ],
        ),
        child: const Icon(Icons.emoji_events, size: 24, color: Colors.white),
      ),
    );
  }
}

enum HapticFeedbackType { light, medium, heavy, selection }

/// Custom GPU painter that renders moving diagonal ground stripes & stepped grass teeth.
class _GroundStripePainter extends CustomPainter {
  final double offset;
  final Color stripeColor;
  final Color grassColor;
  final Color grassBorder;

  const _GroundStripePainter({
    required this.offset,
    required this.stripeColor,
    required this.grassColor,
    required this.grassBorder,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final toothPaint = Paint()
      ..color = grassBorder
      ..style = PaintingStyle.fill;

    const double toothWidth = 8.0;
    const double toothHeight = 4.0;
    final double toothStartX = -toothWidth + (-offset % (toothWidth * 2));

    for (double x = toothStartX;
        x < size.width + toothWidth * 2;
        x += toothWidth * 2) {
      canvas.drawRect(
        Rect.fromLTWH(x, 0, toothWidth, toothHeight),
        toothPaint,
      );
    }

    final stripePaint = Paint()
      ..color = stripeColor
      ..strokeWidth = 3.5
      ..style = PaintingStyle.stroke;

    const double stripeGap = 24.0;
    final double startX = -stripeGap + (-offset % stripeGap);

    for (double x = startX; x < size.width + stripeGap; x += stripeGap) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + 18, toothHeight),
        stripePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _GroundStripePainter oldDelegate) {
    return oldDelegate.offset != offset ||
        oldDelegate.stripeColor != stripeColor ||
        oldDelegate.grassColor != grassColor ||
        oldDelegate.grassBorder != grassBorder;
  }
}

/// Custom GPU painter that draws authentic procedurally scrolling multi-puff clouds.
class _CloudPainter extends CustomPainter {
  final double offset;
  final Color cloudColor;

  const _CloudPainter({
    required this.offset,
    required this.cloudColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final cloudPaint = Paint()
      ..color = cloudColor
      ..style = PaintingStyle.fill;

    final highlightPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..style = PaintingStyle.fill;

    const double spacing = 180.0;
    const double cloudW = 95.0;
    const double baseY = 36.0;
    final double startX = -cloudW * 2 - (offset % spacing);

    for (double x = startX; x < size.width + spacing * 2; x += spacing) {
      final double y = size.height - baseY;

      final baseRRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, y + 6, cloudW, 22),
        const Radius.circular(11),
      );
      canvas.drawRRect(baseRRect, cloudPaint);

      canvas.drawCircle(Offset(x + 24, y + 8), 15, cloudPaint);
      canvas.drawCircle(Offset(x + 24, y + 7), 12, highlightPaint);

      canvas.drawCircle(Offset(x + 50, y + 3), 20, cloudPaint);
      canvas.drawCircle(Offset(x + 50, y + 1), 16, highlightPaint);

      canvas.drawCircle(Offset(x + 74, y + 10), 13, cloudPaint);
      canvas.drawCircle(Offset(x + 74, y + 9), 10, highlightPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _CloudPainter oldDelegate) {
    return oldDelegate.offset != offset || oldDelegate.cloudColor != cloudColor;
  }
}

/// Procedural starfield painter rendering twinkling stars in cosmic and nighttime worlds.
class _StarPainter extends CustomPainter {
  final List<NightStar> stars;
  final double time;

  const _StarPainter({
    required this.stars,
    required this.time,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final s in stars) {
      final double alpha =
          (0.3 + 0.7 * sin(s.twinklePhase + time * s.twinkleSpeed))
              .clamp(0.0, 1.0);
      paint.color = Colors.white.withValues(alpha: alpha);
      canvas.drawCircle(
        Offset(s.xRatio * size.width, s.yRatio * size.height),
        s.baseRadius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StarPainter oldDelegate) =>
      oldDelegate.time != time;
}

/// Simulates a normalized bird trajectory under standard physics for a given arena height.
/// Returns normalized y positions (y / arenaH) per step.
@visibleForTesting
List<double> simulateBirdTrajectory({
  required double arenaH,
  required int steps,
  double step = 1.0 / 120.0,
}) =>
    GameEngine.simulateTrajectory(arenaH: arenaH, steps: steps, step: step);
