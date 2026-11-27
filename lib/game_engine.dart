// Pure Dart Game Engine for Flappy Bird: Skybound Edition.
// Contains zero Flutter dependencies: safe for headless simulation, unit testing, and CLI.

import 'dart:math';

/// Operating states of the Skybound physics engine.
enum GameStatus {
  ready,
  playing,
  paused,
  gameOver,
}

/// Collectible power-up types.
enum PowerUpType {
  shield,
  slowMotion,
  magnet,
  scoreMultiplier,
  ghost,
}

/// An obstacle column pair with a clearance passage.
class PipePair {
  double x;
  double topHeight;
  double gapHeight;
  bool passed;

  PipePair({
    required this.x,
    required this.topHeight,
    required this.gapHeight,
    this.passed = false,
  });
}

/// Collectible Sky Gem floating in the airspace.
class FloatingGem {
  double x;
  double y;
  final double baseY;
  double hoverTime = 0.0;
  bool collected = false;
  final int value;

  FloatingGem({
    required this.x,
    required this.baseY,
    this.value = 2,
  }) : y = baseY;

  void update(double dt) {
    hoverTime += dt;
    y = baseY + sin(hoverTime * 5.0) * 7.0;
  }
}

/// Active status effect currently empowering the flyer.
class ActivePowerUp {
  final PowerUpType type;
  double remainingSeconds;
  final double totalSeconds;

  ActivePowerUp({
    required this.type,
    required this.remainingSeconds,
    required this.totalSeconds,
  });

  double get progress => (remainingSeconds / totalSeconds).clamp(0.0, 1.0);

  bool update(double dt) {
    remainingSeconds -= dt;
    return remainingSeconds > 0.0;
  }
}

/// Collectible power-up beacon drifting between obstacles.
class PowerUpItem {
  double x;
  double y;
  final double baseY;
  final PowerUpType type;
  double hoverTime = 0.0;
  bool collected = false;

  PowerUpItem({
    required this.x,
    required this.baseY,
    required this.type,
  }) : y = baseY;

  void update(double dt) {
    hoverTime += dt;
    y = baseY + sin(hoverTime * 4.5) * 8.0;
  }
}

/// Core simulation engine driving all flight physics, obstacles, scoring, and collisions.
class GameEngine {
  final Random random;

  // Viewport dimensions
  double arenaWidth;
  double arenaHeight;
  double skyHeight;

  // Operating state
  GameStatus status;
  int score;
  int streak;
  int gemsThisGame;
  int gemPickupsThisGame;
  int flapsThisGame;
  int bestScore;
  bool isNewHighScore;

  // Bird state
  double birdX;
  double birdY;
  double velocity;
  double rotation;
  double readyHoverTime;
  double worldTime;
  double flapPulse;
  double wingCycle;

  // Effects & timers
  double screenShakeIntensity;
  double worldIntroTimer;
  double toastTimer;
  double shieldInvulnerableTime;
  DateTime? gameOverTime;

  // Obstacles, Collectibles & Power-ups
  final List<PipePair> pipes = [];
  final List<FloatingGem> gems = [];
  final List<PowerUpItem> powerUpItems = [];
  final List<ActivePowerUp> activePowerUps = [];
  double pipeSpacing = 240.0;

  // Default power-up durations in seconds
  static const Map<PowerUpType, double> defaultPowerUpDurations = {
    PowerUpType.shield: 12.0,
    PowerUpType.slowMotion: 8.0,
    PowerUpType.magnet: 10.0,
    PowerUpType.scoreMultiplier: 10.0,
    PowerUpType.ghost: 6.0,
  };

  // Reference constants (at reference arena height of 700.0 px)
  static const double referenceHitboxRadius = 11.5;
  static const double referenceBirdVisualSize = 64.0;
  static const double referencePipeWidth = 68.0;

  // Event callbacks
  void Function(int points, int currentScore, int streak)? onScore;
  void Function(int gemValue, double x, double y)? onGemCollected;
  void Function(PowerUpType type)? onPowerUpActivated;
  void Function(double x, double y)? onShieldDeflected;
  void Function()? onGameOver;
  void Function(double x, double y)? onFlap;
  void Function(int streak, String message)? onComboMilestone;
  void Function(int newBestScore)? onHighScore;

  GameEngine({
    this.arenaWidth = 400.0,
    this.arenaHeight = 700.0,
    this.skyHeight = 560.0,
    this.bestScore = 0,
    Random? rng,
  })  : random = rng ?? Random(),
        status = GameStatus.ready,
        score = 0,
        streak = 0,
        gemsThisGame = 0,
        gemPickupsThisGame = 0,
        flapsThisGame = 0,
        isNewHighScore = false,
        birdX = 100.0,
        birdY = 250.0,
        velocity = 0.0,
        rotation = 0.0,
        readyHoverTime = 0.0,
        worldTime = 0.0,
        flapPulse = 1.0,
        wingCycle = 0.0,
        screenShakeIntensity = 0.0,
        worldIntroTimer = 0.0,
        toastTimer = 0.0,
        shieldInvulnerableTime = 0.0 {
    initPipes();
  }

  // --- Dynamic Scaling & Difficulty Curve ---
  double get scale => arenaHeight / 700.0;
  double get birdCollisionRadius => referenceHitboxRadius * scale;
  double get birdVisualSize => referenceBirdVisualSize * scale;
  double get pipeWidth => referencePipeWidth * scale;

  double get difficultyProgress => (score / 40.0).clamp(0.0, 1.0);
  double get currentGravity => (460.0 + (difficultyProgress * 280.0)) * scale;
  double get currentJumpVelocity =>
      (-240.0 - (difficultyProgress * 65.0)) * scale;
  double get currentMaxFallSpeed =>
      (290.0 + (difficultyProgress * 110.0)) * scale;

  double get currentPipeSpeed {
    final base = (90.0 + (difficultyProgress * 75.0)) * scale;
    return isSlowMo ? base * 0.60 : base;
  }

  double getDynamicGap(double skyH) {
    final double absoluteMax =
        (skyH - 65.0 * scale).clamp(90.0 * scale, 280.0 * scale);
    final double maxGap =
        min(absoluteMax, (skyH * 0.44).clamp(190.0 * scale, 270.0 * scale));
    final double minGap = min(maxGap - 30.0 * scale,
        (skyH * 0.27).clamp(120.0 * scale, 160.0 * scale));
    return (maxGap - (difficultyProgress * (maxGap - minGap)))
        .clamp(85.0 * scale, absoluteMax);
  }

  double getDynamicSpacing(double arenaW) {
    return (arenaW * 0.95 - (difficultyProgress * 90.0 * scale))
        .clamp(230.0 * scale, 380.0 * scale);
  }

  // Active status queries
  bool get hasShield => activePowerUps.any((p) => p.type == PowerUpType.shield);
  bool get isGhost => activePowerUps.any((p) => p.type == PowerUpType.ghost);
  bool get isSlowMo =>
      activePowerUps.any((p) => p.type == PowerUpType.slowMotion);
  bool get isMagnet => activePowerUps.any((p) => p.type == PowerUpType.magnet);
  bool get is2xMultiplier =>
      activePowerUps.any((p) => p.type == PowerUpType.scoreMultiplier);

  // --- Dimensions & Initializations ---
  void setDimensions({
    required double arenaW,
    required double arenaH,
    required double skyH,
  }) {
    final changed =
        arenaWidth != arenaW || arenaHeight != arenaH || skyHeight != skyH;
    arenaWidth = arenaW;
    arenaHeight = arenaH;
    skyHeight = skyH;
    birdX = arenaW * 0.28;

    if (changed && (status == GameStatus.ready || pipes.isEmpty)) {
      initPipes();
      birdY = skyH * 0.40;
    } else if (pipes.isEmpty) {
      initPipes();
    }
  }

  void initPipes() {
    pipes.clear();
    gems.clear();
    powerUpItems.clear();
    activePowerUps.clear();
    pipeSpacing = getDynamicSpacing(arenaWidth);

    final double firstPipeX = arenaWidth + 100.0 * scale;
    for (int i = 0; i < 3; i++) {
      final pipe = PipePair(
        x: firstPipeX + (i * pipeSpacing),
        topHeight: 120.0 * scale,
        gapHeight: 270.0 * scale,
      );
      randomizePipe(pipe, skyHeight, isFirstPipe: i == 0);
      pipes.add(pipe);
    }
  }

  void randomizePipe(PipePair pipe, double skyH, {bool isFirstPipe = false}) {
    final double maxPossibleGap =
        (skyH - 65.0 * scale).clamp(85.0 * scale, 280.0 * scale);
    final double rawGap = isFirstPipe
        ? (skyH * 0.44).clamp(190.0 * scale, 275.0 * scale)
        : getDynamicGap(skyH);
    final double gap = rawGap.clamp(85.0 * scale, maxPossibleGap);

    final double minPipe = (skyH * 0.08).clamp(25.0 * scale, 45.0 * scale);
    final double maxTop = max(minPipe, skyH - gap - minPipe);

    double top;
    if (isFirstPipe) {
      final double targetTop = (skyH * 0.40) - (gap / 2);
      top = targetTop.clamp(minPipe, maxTop);
    } else {
      final double available = max(0.0, maxTop - minPipe);
      top = minPipe + (available > 0 ? random.nextDouble() * available : 0.0);
    }

    pipe.topHeight = top;
    pipe.gapHeight = gap;
    pipe.passed = false;

    // 70% chance to spawn a Sky Gem
    if (random.nextDouble() < 0.70) {
      gems.add(
        FloatingGem(
          x: pipe.x + (pipeWidth / 2),
          baseY: top + (gap / 2),
          value: 2,
        ),
      );
    }

    // 20% chance to spawn a Power-Up Item between obstacles
    if (random.nextDouble() < 0.20) {
      const types = PowerUpType.values;
      final type = types[random.nextInt(types.length)];
      powerUpItems.add(
        PowerUpItem(
          x: pipe.x + (pipeSpacing * 0.50),
          baseY: (skyH * 0.40)
              .clamp(minPipe + 40.0 * scale, skyH - minPipe - 40.0 * scale),
          type: type,
        ),
      );
    }
  }

  // --- Controls & State Transitions ---
  void start() {
    status = GameStatus.playing;
    shieldInvulnerableTime = 1.5; // Spawn grace period
    final double firstPipeX = max(arenaWidth * 1.15, arenaWidth + 80.0 * scale);
    for (int i = 0; i < pipes.length; i++) {
      pipes[i].x = firstPipeX + (i * pipeSpacing);
      pipes[i].passed = false;
    }
    jump();
  }

  void jump() {
    flapsThisGame++;
    velocity = isSlowMo ? currentJumpVelocity * 0.72 : currentJumpVelocity;
    rotation = -0.38;
    flapPulse = 1.14;
    onFlap?.call(birdX, birdY);
  }

  void restart() {
    status = GameStatus.ready;
    score = 0;
    streak = 0;
    flapsThisGame = 0;
    gemsThisGame = 0;
    gemPickupsThisGame = 0;
    isNewHighScore = false;
    velocity = 0.0;
    rotation = 0.0;
    readyHoverTime = 0.0;
    gameOverTime = null;
    flapPulse = 1.0;
    birdY = skyHeight * 0.40;
    worldIntroTimer = 0.0;
    gems.clear();
    powerUpItems.clear();
    activePowerUps.clear();
    initPipes();
  }

  void pause() {
    if (status == GameStatus.playing) {
      status = GameStatus.paused;
    }
  }

  void resume() {
    if (status == GameStatus.paused) {
      status = GameStatus.playing;
    }
  }

  void activatePowerUp(PowerUpType type, [double? duration]) {
    final activeDuration = duration ?? defaultPowerUpDurations[type] ?? 10.0;
    shieldInvulnerableTime = max(shieldInvulnerableTime, 1.2);

    activePowerUps.removeWhere((p) => p.type == type);
    activePowerUps.add(
      ActivePowerUp(
        type: type,
        remainingSeconds: activeDuration,
        totalSeconds: activeDuration,
      ),
    );

    onPowerUpActivated?.call(type);
  }

  // --- Simulation Step ---
  void step(double dt) {
    worldTime += dt;
    wingCycle = (wingCycle + dt * 4.0) % 1.0;

    if (worldIntroTimer > 0) {
      worldIntroTimer -= dt;
    }

    if (toastTimer > 0) {
      toastTimer -= dt;
    }

    if (screenShakeIntensity > 0) {
      screenShakeIntensity =
          (screenShakeIntensity - dt * 25.0).clamp(0.0, 20.0);
    }

    if (shieldInvulnerableTime > 0) {
      shieldInvulnerableTime -= dt;
    }

    activePowerUps.removeWhere((p) => !p.update(dt));

    final effectivePipeSpeed = currentPipeSpeed;
    final effectiveGravity = isSlowMo ? currentGravity * 0.65 : currentGravity;
    final effectiveMaxFall =
        isSlowMo ? currentMaxFallSpeed * 0.70 : currentMaxFallSpeed;

    switch (status) {
      case GameStatus.ready:
        readyHoverTime += dt;
        birdY = (skyHeight * 0.40) + sin(readyHoverTime * 5.0) * (8.0 * scale);
        rotation = sin(readyHoverTime * 5.0) * 0.08;
        velocity = 0.0;
        flapPulse = 1.0 + (sin(readyHoverTime * 10.0).abs() * 0.05);
        break;

      case GameStatus.playing:
        velocity += effectiveGravity * dt;
        if (velocity > effectiveMaxFall) {
          velocity = effectiveMaxFall;
        }
        birdY += velocity * dt;

        // Ceiling safety: keep bird bounded
        if (birdY < birdCollisionRadius) {
          birdY = birdCollisionRadius;
          if (velocity < 0) velocity = 0.0;
        }

        if (velocity < -50.0) {
          rotation = -0.38;
        } else {
          rotation = (rotation + 2.8 * dt).clamp(-0.38, 1.20);
        }

        // Pylons
        for (final pipe in pipes) {
          pipe.x -= effectivePipeSpeed * dt;

          if (!pipe.passed && (birdX > pipe.x + (pipeWidth / 2))) {
            pipe.passed = true;
            final pts = is2xMultiplier ? 2 : 1;
            score += pts;
            streak++;

            _checkComboMilestones();

            if (score > bestScore) {
              bestScore = score;
              isNewHighScore = true;
              onHighScore?.call(bestScore);
            }

            onScore?.call(pts, score, streak);
          }

          if (pipe.x < -pipeWidth - 20.0 * scale) {
            final double rightmostX = pipes.map((p) => p.x).reduce(max);
            pipeSpacing = getDynamicSpacing(arenaWidth);
            pipe.x = rightmostX + pipeSpacing;
            randomizePipe(pipe, skyHeight);
          }
        }

        // Gems
        for (final gem in gems) {
          gem.x -= effectivePipeSpeed * dt;

          final double magnetRadius = 180.0 * scale;
          final double magnetSpeed = 240.0 * scale;
          if (isMagnet && !gem.collected) {
            final dx = birdX - gem.x;
            final dy = birdY - gem.y;
            final dist = sqrt(dx * dx + dy * dy);
            if (dist < magnetRadius && dist > 0.001) {
              gem.x += (dx / dist) * magnetSpeed * dt;
              gem.y += (dy / dist) * magnetSpeed * dt;
            }
          }

          gem.update(dt);

          if (!gem.collected) {
            final double dx = (gem.x - birdX).abs();
            final double dy = (gem.y - birdY).abs();
            final double gemPickupRadius = 30.0 * scale;
            if (dx < gemPickupRadius && dy < gemPickupRadius) {
              gem.collected = true;
              gemPickupsThisGame += 1;
              final gemVal = is2xMultiplier ? gem.value * 2 : gem.value;
              score += gemVal;
              gemsThisGame += gemVal;

              if (score > bestScore) {
                bestScore = score;
                isNewHighScore = true;
                onHighScore?.call(bestScore);
              }

              onGemCollected?.call(gemVal, gem.x, gem.y);
            }
          }
        }
        gems.removeWhere(
            (g) => g.x < -40.0 * scale || (g.collected && g.hoverTime > 0.35));

        // Power-Ups
        for (final pup in powerUpItems) {
          pup.x -= effectivePipeSpeed * dt;

          final double pupAttractRadius = 95.0 * scale;
          final double pupAttractSpeed = 160.0 * scale;
          if (!pup.collected) {
            final double ddx = birdX - pup.x;
            final double ddy = birdY - pup.y;
            final double dist = sqrt(ddx * ddx + ddy * ddy);
            if (dist < pupAttractRadius && dist > 0.001) {
              pup.x += (ddx / dist) * pupAttractSpeed * dt;
              pup.y += (ddy / dist) * pupAttractSpeed * dt;
            }
          }

          pup.update(dt);

          if (!pup.collected) {
            final double dx = (pup.x - birdX).abs();
            final double dy = (pup.y - birdY).abs();
            final double pupPickupRadius = 38.0 * scale;
            if (dx < pupPickupRadius && dy < pupPickupRadius) {
              pup.collected = true;
              activatePowerUp(pup.type);
            }
          }
        }
        powerUpItems.removeWhere((p) => p.x < -40.0 * scale || p.collected);

        checkCollisions();
        break;

      case GameStatus.gameOver:
        final double groundLimit = skyHeight - birdCollisionRadius;
        if (birdY < groundLimit) {
          velocity += currentGravity * 1.5 * dt;
          birdY = (birdY + velocity * dt).clamp(0.0, groundLimit);
          rotation = 1.3;
        }
        break;

      case GameStatus.paused:
        break;
    }
  }

  void _checkComboMilestones() {
    if (streak == 3) {
      onComboMilestone?.call(streak, 'x3 STREAK!');
    } else if (streak == 5) {
      onComboMilestone?.call(streak, 'PERFECT!');
    } else if (streak >= 10 && streak % 5 == 0) {
      onComboMilestone?.call(streak, 'UNSTOPPABLE!');
    }
  }

  // --- Collision Detection ---
  void checkCollisions() {
    if (shieldInvulnerableTime > 0) return;

    // Ceiling safety: never lethal
    if (birdY < birdCollisionRadius) {
      birdY = birdCollisionRadius;
      if (velocity < 0) velocity = 0.0;
    }

    // Ground collision test
    final double groundLimit = skyHeight - birdCollisionRadius;
    if (birdY >= groundLimit) {
      birdY = groundLimit;
      handleCollisionImpact();
      return;
    }

    // Ghost mode bypasses all obstacle collisions
    if (isGhost) return;

    // Circle-to-AABB pipe collision
    for (final pipe in pipes) {
      if (pipe.x > birdX + birdCollisionRadius + 12.0 * scale ||
          pipe.x + pipeWidth < birdX - birdCollisionRadius - 12.0 * scale) {
        continue;
      }

      final bool topHit = checkCircleRectCollision(
        cx: birdX,
        cy: birdY,
        radius: birdCollisionRadius,
        rx: pipe.x + 5.0 * scale,
        ry: 0.0,
        rw: pipeWidth - 10.0 * scale,
        rh: max(0.0, pipe.topHeight - 4.0 * scale),
      );

      final double bottomPipeY = pipe.topHeight + pipe.gapHeight;
      final double bottomPipeH = max(45.0 * scale, skyHeight - bottomPipeY);
      final bool bottomHit = checkCircleRectCollision(
        cx: birdX,
        cy: birdY,
        radius: birdCollisionRadius,
        rx: pipe.x + 5.0 * scale,
        ry: bottomPipeY + 4.0 * scale,
        rw: pipeWidth - 10.0 * scale,
        rh: bottomPipeH,
      );

      if (topHit || bottomHit) {
        handleCollisionImpact();
        return;
      }
    }
  }

  /// Calculates Euclidean distance between circle center and the closest point on an AABB.
  static bool checkCircleRectCollision({
    required double cx,
    required double cy,
    required double radius,
    required double rx,
    required double ry,
    required double rw,
    required double rh,
  }) {
    final double closestX = cx.clamp(rx, rx + rw);
    final double closestY = cy.clamp(ry, ry + rh);
    final double dx = cx - closestX;
    final double dy = cy - closestY;
    return (dx * dx + dy * dy) < (radius * radius);
  }

  void handleCollisionImpact() {
    if (hasShield) {
      activePowerUps.removeWhere((p) => p.type == PowerUpType.shield);
      shieldInvulnerableTime = 1.4; // Safety clearance window
      screenShakeIntensity = 4.0;
      velocity = -110.0 * scale; // Gentle deflection bounce
      onShieldDeflected?.call(birdX, birdY);
      return;
    }

    triggerGameOver();
  }

  void triggerGameOver() {
    if (status == GameStatus.gameOver) return;

    gameOverTime = DateTime.now();
    streak = 0;
    screenShakeIntensity = 12.0;
    status = GameStatus.gameOver;
    velocity = 80.0 * scale;

    onGameOver?.call();
  }

  /// Simulates a normalized bird trajectory under standard physics for a given arena height.
  /// Pure Dart, headlessly verifiable across resolutions.
  static List<double> simulateTrajectory({
    required double arenaH,
    required int steps,
    double step = 1.0 / 120.0,
  }) {
    final double scale = arenaH / 700.0;
    final double gravity = 460.0 * scale;
    final double jumpVelocity = -240.0 * scale;
    final double maxFall = 290.0 * scale;

    double y = arenaH * 0.40;
    double velocity = jumpVelocity;
    final trajectory = <double>[y / arenaH];

    for (int i = 0; i < steps; i++) {
      velocity += gravity * step;
      if (velocity > maxFall) {
        velocity = maxFall;
      }
      y += velocity * step;
      trajectory.add(y / arenaH);
    }
    return trajectory;
  }
}
