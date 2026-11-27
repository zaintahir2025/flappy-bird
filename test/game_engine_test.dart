import 'package:flutter_test/flutter_test.dart';
import 'package:flappy_bird/game_engine.dart';

void main() {
  group('Phase 3 - GameEngine Unit Tests', () {
    group('Circle-to-Rect Collision Detection', () {
      test('Identifies penetration and edge intersection accurately', () {
        // AABB: x in [100, 200], y in [100, 300]
        const double rx = 100.0;
        const double ry = 100.0;
        const double rw = 100.0;
        const double rh = 200.0;
        const double radius = 11.5;

        // 1. Circle center entirely inside rectangle
        expect(
          GameEngine.checkCircleRectCollision(
            cx: 150.0,
            cy: 150.0,
            radius: radius,
            rx: rx,
            ry: ry,
            rw: rw,
            rh: rh,
          ),
          isTrue,
        );

        // 2. Circle intersecting left edge (cx = 95, dist to edge = 5 < 11.5)
        expect(
          GameEngine.checkCircleRectCollision(
            cx: 95.0,
            cy: 150.0,
            radius: radius,
            rx: rx,
            ry: ry,
            rw: rw,
            rh: rh,
          ),
          isTrue,
        );

        // 3. Circle outside left edge (cx = 80, dist to edge = 20 > 11.5)
        expect(
          GameEngine.checkCircleRectCollision(
            cx: 80.0,
            cy: 150.0,
            radius: radius,
            rx: rx,
            ry: ry,
            rw: rw,
            rh: rh,
          ),
          isFalse,
        );

        // 4. Corner intersection: near top-left corner (100, 100)
        // Offset by (8, 8): distance = sqrt(64+64) = 11.31 < 11.5 -> intersects
        expect(
          GameEngine.checkCircleRectCollision(
            cx: 92.0,
            cy: 92.0,
            radius: radius,
            rx: rx,
            ry: ry,
            rw: rw,
            rh: rh,
          ),
          isTrue,
        );

        // Offset by (9, 9): distance = sqrt(81+81) = 12.72 > 11.5 -> misses
        expect(
          GameEngine.checkCircleRectCollision(
            cx: 91.0,
            cy: 91.0,
            radius: radius,
            rx: rx,
            ry: ry,
            rw: rw,
            rh: rh,
          ),
          isFalse,
        );
      });
    });

    group('Difficulty Progression Curve', () {
      test('Scales gravity, jump velocity, and pipe speed smoothly with score',
          () {
        final engine = GameEngine(arenaHeight: 700.0);
        expect(engine.scale, closeTo(1.0, 1e-6));

        // Score 0: Floatiness & welcoming physics
        engine.score = 0;
        expect(engine.difficultyProgress, closeTo(0.0, 1e-6));
        expect(engine.currentGravity, closeTo(460.0, 1e-6));
        expect(engine.currentJumpVelocity, closeTo(-240.0, 1e-6));
        expect(engine.currentMaxFallSpeed, closeTo(290.0, 1e-6));
        expect(engine.currentPipeSpeed, closeTo(90.0, 1e-6));

        // Score 20: Halfway progression
        engine.score = 20;
        expect(engine.difficultyProgress, closeTo(0.5, 1e-6));
        expect(engine.currentGravity, closeTo(600.0, 1e-6));
        expect(engine.currentJumpVelocity, closeTo(-272.5, 1e-6));
        expect(engine.currentMaxFallSpeed, closeTo(345.0, 1e-6));
        expect(engine.currentPipeSpeed, closeTo(127.5, 1e-6));

        // Score 40+: Capped at master arcade difficulty
        engine.score = 40;
        expect(engine.difficultyProgress, closeTo(1.0, 1e-6));
        expect(engine.currentGravity, closeTo(740.0, 1e-6));
        expect(engine.currentJumpVelocity, closeTo(-305.0, 1e-6));
        expect(engine.currentMaxFallSpeed, closeTo(400.0, 1e-6));
        expect(engine.currentPipeSpeed, closeTo(165.0, 1e-6));

        // Beyond score 40, clamps to maximum
        engine.score = 100;
        expect(engine.difficultyProgress, closeTo(1.0, 1e-6));
        expect(engine.currentGravity, closeTo(740.0, 1e-6));
      });

      test('Dynamic pipe gap and spacing decrease as score rises', () {
        final engine = GameEngine(arenaHeight: 700.0, skyHeight: 560.0);
        engine.score = 0;
        final initialGap = engine.getDynamicGap(560.0);
        final initialSpacing = engine.getDynamicSpacing(400.0);

        engine.score = 40;
        final hardGap = engine.getDynamicGap(560.0);
        final hardSpacing = engine.getDynamicSpacing(400.0);

        expect(hardGap, lessThan(initialGap));
        expect(hardSpacing, lessThan(initialSpacing));
      });
    });

    group('Shield Absorption', () {
      test(
          'Shield absorbs lethal collision, triggers deflection, and keeps player alive',
          () {
        final engine = GameEngine(arenaHeight: 700.0, skyHeight: 560.0);
        engine.start();
        expect(engine.status, GameStatus.playing);

        // Activate shield
        engine.activatePowerUp(PowerUpType.shield);
        expect(engine.hasShield, isTrue);

        bool shieldDeflectedFired = false;
        double? deflectX;
        double? deflectY;
        engine.onShieldDeflected = (x, y) {
          shieldDeflectedFired = true;
          deflectX = x;
          deflectY = y;
        };

        // Simulate collision impact directly
        engine.handleCollisionImpact();

        // Verify shield consumed, grace window applied, velocity deflected upward
        expect(engine.hasShield, isFalse);
        expect(shieldDeflectedFired, isTrue);
        expect(deflectX, closeTo(engine.birdX, 1e-6));
        expect(deflectY, closeTo(engine.birdY, 1e-6));
        expect(engine.shieldInvulnerableTime, greaterThan(1.0));
        expect(engine.velocity, closeTo(-110.0, 1e-6));
        // Status MUST stay playing!
        expect(engine.status, GameStatus.playing);
      });
    });

    group('Ghost Mode', () {
      test('Ghost power-up bypasses pipe collisions completely', () {
        final engine = GameEngine(arenaHeight: 700.0, skyHeight: 560.0);
        engine.start();

        // Expire initial spawn invulnerability
        engine.shieldInvulnerableTime = 0.0;

        // Position bird directly inside the top pipe
        final firstPipe = engine.pipes.first;
        firstPipe.x = engine.birdX;
        firstPipe.topHeight = 250.0;
        engine.birdY = 100.0; // Deep inside top pipe

        // Activate ghost
        engine.activatePowerUp(PowerUpType.ghost);
        expect(engine.isGhost, isTrue);

        // Check collisions: should NOT trigger game over
        engine.checkCollisions();
        expect(engine.status, GameStatus.playing);
        expect(engine.gameOverTime, isNull);

        // When ghost expires, the same position causes game over
        engine.activePowerUps.clear();
        expect(engine.isGhost, isFalse);
        engine.shieldInvulnerableTime = 0.0;

        engine.checkCollisions();
        expect(engine.status, GameStatus.gameOver);
        expect(engine.gameOverTime, isNotNull);
      });
    });
  });
}
