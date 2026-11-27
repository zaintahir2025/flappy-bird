// High-performance unified CustomPainter rendering pipes, flyer, and particle effects.
// Drives 60-120 FPS game rendering via a single Listenable repaint notifier with cached Paints and Shaders.

import 'dart:math';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import 'bird_characters.dart';
import 'bird_face_asset.dart';
import 'game_engine.dart';
import 'game_models.dart';
import 'particle_effects.dart';

/// Pre-allocated, cached GPU Paints and Shaders keyed by WorldBiome to prevent GC allocations every frame.
class BiomePaintCache {
  WorldBiome? _cachedBiome;
  double _cachedPipeWidth = 0.0;
  double _cachedScale = 0.0;

  late Paint chassisPaint;
  late Paint capTopPaint;
  late Paint capBottomPaint;
  late Paint conduitPaint;
  late Paint borderPaint;
  late Paint diodeLensPaint;

  void ensureCache({
    required WorldBiomeData worldData,
    required double pipeWidth,
    required double scale,
    required double skyH,
  }) {
    if (_cachedBiome == worldData.biome &&
        _cachedPipeWidth == pipeWidth &&
        _cachedScale == scale) {
      return;
    }

    _cachedBiome = worldData.biome;
    _cachedPipeWidth = pipeWidth;
    _cachedScale = scale;

    final primary = worldData.pipePrimary;
    final secondary = worldData.pipeSecondary;
    final border = worldData.pipeBorder;

    // 1. Chassis metallic gradient paint
    final chassisGradient = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        Color.lerp(secondary, Colors.white, 0.35)!,
        Color.lerp(secondary, Colors.white, 0.12)!,
        secondary,
        Color.lerp(secondary, Colors.black, 0.20)!,
        Color.lerp(secondary, Colors.black, 0.45)!,
      ],
      stops: const [0.0, 0.15, 0.50, 0.85, 1.0],
    );
    chassisPaint = Paint()
      ..shader =
          chassisGradient.createShader(Rect.fromLTWH(0, 0, pipeWidth, 1000))
      ..style = PaintingStyle.fill;

    // 2. Cap top gradient paint (for hanging top pipe)
    final capTopGradient = LinearGradient(
      begin: Alignment.bottomCenter,
      end: Alignment.topCenter,
      colors: [
        Color.lerp(primary, Colors.white, 0.40)!,
        primary,
        secondary,
      ],
    );
    capTopPaint = Paint()
      ..shader = capTopGradient.createShader(
          Rect.fromLTWH(0, 0, pipeWidth + 10.0 * scale, 24.0 * scale))
      ..style = PaintingStyle.fill;

    // 3. Cap bottom gradient paint (for rising bottom pipe)
    final capBottomGradient = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Color.lerp(primary, Colors.white, 0.40)!,
        primary,
        secondary,
      ],
    );
    capBottomPaint = Paint()
      ..shader = capBottomGradient.createShader(
          Rect.fromLTWH(0, 0, pipeWidth + 10.0 * scale, 24.0 * scale))
      ..style = PaintingStyle.fill;

    // 4. Conduit glowing vertical strip paint
    final conduitGradient = LinearGradient(
      begin: Alignment.centerLeft,
      end: Alignment.centerRight,
      colors: [
        primary.withValues(alpha: 0.3),
        Colors.white.withValues(alpha: 0.8),
        primary.withValues(alpha: 0.3),
      ],
    );
    conduitPaint = Paint()
      ..shader =
          conduitGradient.createShader(Rect.fromLTWH(0, 0, 6.0 * scale, 1000))
      ..style = PaintingStyle.fill;

    // 5. Border paint
    borderPaint = Paint()
      ..color = border
      ..strokeWidth = 2.2
      ..style = PaintingStyle.stroke;

    // 6. Emitter diode lens paint
    diodeLensPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
  }
}

/// Unified CustomPainter that composites pipes, particles, and the flyer in a single GPU pass.
class GameScenePainter extends CustomPainter {
  final GameEngine engine;
  final WorldBiomeData worldData;
  final BirdSkinConfig skinConfig;
  final double scale;
  final double skyH;
  final double pipeWidth;
  final ui.Image? birdImage;
  final Map<BirdSkinId, ui.Image>? skinImages;

  final List<FlapRing> flapRings;
  final List<Particle> particles;
  final List<FloatingGem> gems;
  final List<PowerUpItem> powerUps;
  final List<AmbientParticle> ambientParticles;
  final List<FloatingPopupText> floatingTexts;
  final BiomePaintCache paintCache;

  GameScenePainter({
    required super.repaint,
    required this.engine,
    required this.worldData,
    required this.skinConfig,
    required this.scale,
    required this.skyH,
    required this.pipeWidth,
    required this.birdImage,
    this.skinImages,
    required this.flapRings,
    required this.particles,
    required this.gems,
    required this.powerUps,
    required this.ambientParticles,
    required this.floatingTexts,
    required this.paintCache,
  });

  @override
  void paint(Canvas canvas, Size size) {
    paintCache.ensureCache(
      worldData: worldData,
      pipeWidth: pipeWidth,
      scale: scale,
      skyH: skyH,
    );

    // 1. Draw Obstacle Aero Pylons (Pipes)
    _drawPipes(canvas, size);

    // 2. Draw Particles, Gems, Power-Ups, and Texts
    _drawParticlesAndCollectibles(canvas, size);

    // 3. Draw Legendary Flyer (Bird)
    _drawBird(canvas);
  }

  void _drawPipes(Canvas canvas, Size size) {
    final capH = 24.0 * scale;
    final capExtraW = 10.0 * scale;
    final totalW = pipeWidth + capExtraW;

    for (final pipe in engine.pipes) {
      final pylonX = pipe.x;
      final capX = pylonX - 5.0 * scale;

      // --- Top Barrier (Hanging) ---
      final topHeight = pipe.topHeight;
      if (topHeight > 0) {
        final shaftH = max(0.0, topHeight - capH);

        // Shaft body
        if (shaftH > 0) {
          canvas.save();
          canvas.translate(pylonX, 0);
          canvas.drawRect(
              Rect.fromLTWH(0, 0, pipeWidth, shaftH), paintCache.chassisPaint);
          canvas.restore();

          // Conduit
          final conduitX = pylonX + (pipeWidth - 6.0 * scale) / 2;
          canvas.save();
          canvas.translate(conduitX, 0);
          canvas.drawRect(Rect.fromLTWH(0, 0, 6.0 * scale, shaftH),
              paintCache.conduitPaint);
          canvas.restore();

          // Left/right shaft borders
          canvas.drawLine(Offset(pylonX, 0), Offset(pylonX, shaftH),
              paintCache.borderPaint);
          canvas.drawLine(Offset(pylonX + pipeWidth, 0),
              Offset(pylonX + pipeWidth, shaftH), paintCache.borderPaint);
        }

        // Cap at the bottom edge of hanging pylon
        final capRect = Rect.fromLTWH(capX, topHeight - capH, totalW, capH);
        final capRRect = RRect.fromRectAndCorners(
          capRect,
          bottomLeft: Radius.circular(8 * scale),
          bottomRight: Radius.circular(8 * scale),
        );
        canvas.drawRRect(capRRect, paintCache.capTopPaint);
        canvas.drawRRect(capRRect, paintCache.borderPaint);

        // Diode lens in cap
        final lensRect = Rect.fromCenter(
          center: Offset(capX + totalW / 2, topHeight - capH / 2),
          width: totalW * 0.55,
          height: 6 * scale,
        );
        canvas.drawRRect(
            RRect.fromRectAndRadius(lensRect, Radius.circular(3 * scale)),
            paintCache.diodeLensPaint);
      }

      // --- Bottom Barrier (Rising) ---
      final bottomTopY = pipe.topHeight + pipe.gapHeight;
      final bottomTotalH = max(40.0 * scale, skyH - bottomTopY);

      if (bottomTotalH > 0) {
        final shaftH = max(0.0, bottomTotalH - capH);

        // Cap on top of rising pylon
        final capRect = Rect.fromLTWH(capX, bottomTopY, totalW, capH);
        final capRRect = RRect.fromRectAndCorners(
          capRect,
          topLeft: Radius.circular(8 * scale),
          topRight: Radius.circular(8 * scale),
        );
        canvas.drawRRect(capRRect, paintCache.capBottomPaint);
        canvas.drawRRect(capRRect, paintCache.borderPaint);

        // Diode lens in cap
        final lensRect = Rect.fromCenter(
          center: Offset(capX + totalW / 2, bottomTopY + capH / 2),
          width: totalW * 0.55,
          height: 6 * scale,
        );
        canvas.drawRRect(
            RRect.fromRectAndRadius(lensRect, Radius.circular(3 * scale)),
            paintCache.diodeLensPaint);

        // Shaft beneath cap
        final shaftY = bottomTopY + capH;
        if (shaftH > 0) {
          canvas.save();
          canvas.translate(pylonX, shaftY);
          canvas.drawRect(
              Rect.fromLTWH(0, 0, pipeWidth, shaftH), paintCache.chassisPaint);
          canvas.restore();

          // Conduit
          final conduitX = pylonX + (pipeWidth - 6.0 * scale) / 2;
          canvas.save();
          canvas.translate(conduitX, shaftY);
          canvas.drawRect(Rect.fromLTWH(0, 0, 6.0 * scale, shaftH),
              paintCache.conduitPaint);
          canvas.restore();

          // Left/right shaft borders
          canvas.drawLine(Offset(pylonX, shaftY),
              Offset(pylonX, shaftY + shaftH), paintCache.borderPaint);
          canvas.drawLine(
              Offset(pylonX + pipeWidth, shaftY),
              Offset(pylonX + pipeWidth, shaftY + shaftH),
              paintCache.borderPaint);
        }
      }
    }
  }

  void _drawParticlesAndCollectibles(Canvas canvas, Size size) {
    // 1. Ambient World Particles
    for (final ap in ambientParticles) {
      final double glowAlpha = 0.4 + 0.4 * sin(ap.phase);
      final pPaint = Paint()
        ..color = ap.color.withValues(alpha: glowAlpha.clamp(0.0, 1.0))
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset(ap.x, ap.y), ap.size, pPaint);
    }

    // 2. Flap Shockwave Rings
    for (final ring in flapRings) {
      final ringPaint = Paint()
        ..color = ring.color.withValues(alpha: ring.opacity.clamp(0.0, 1.0))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(Offset(ring.x, ring.y), ring.radius, ringPaint);
    }

    // 3. Transient Flight Particles
    for (final p in particles) {
      final pPaint = Paint()
        ..color = p.color.withValues(alpha: p.opacity.clamp(0.0, 1.0))
        ..style = PaintingStyle.fill;

      if (p.trailType == ParticleTrailType.lightningArcs) {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset(p.x, p.y),
            width: p.size * 1.5,
            height: p.size * 0.8,
          ),
          pPaint,
        );
      } else {
        canvas.drawCircle(Offset(p.x, p.y), p.size, pPaint);
      }
    }

    // 4. Collectible Sky Gems
    for (final gem in gems) {
      if (gem.collected) continue;
      final gemCenter = Offset(gem.x, gem.y);
      const double gemR = 12.0;

      final glowPaint = Paint()
        ..color = const Color(0x66FFD700)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
      canvas.drawCircle(gemCenter, gemR + 3, glowPaint);

      final path = Path()
        ..moveTo(gemCenter.dx, gemCenter.dy - gemR)
        ..lineTo(gemCenter.dx + gemR, gemCenter.dy)
        ..lineTo(gemCenter.dx, gemCenter.dy + gemR)
        ..lineTo(gemCenter.dx - gemR, gemCenter.dy)
        ..close();

      final gemPaint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFFF9C4),
            Color(0xFFFFD54F),
            Color(0xFFFFB300),
          ],
        ).createShader(Rect.fromCircle(center: gemCenter, radius: gemR))
        ..style = PaintingStyle.fill;

      canvas.drawPath(path, gemPaint);

      final facetPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;

      canvas.drawLine(
        Offset(gemCenter.dx - 4, gemCenter.dy - 4),
        Offset(gemCenter.dx + 4, gemCenter.dy + 4),
        facetPaint,
      );
    }

    // 5. Collectible Power-Up Orbs
    for (final pup in powerUps) {
      if (pup.collected) continue;
      final center = Offset(pup.x, pup.y);
      const double orbR = 14.0;
      final pupData = PowerUpData.of(pup.type);

      final haloPaint = Paint()
        ..color = pupData.color.withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawCircle(center, orbR + 4, haloPaint);

      final bubblePaint = Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.white,
            pupData.color,
            Color.lerp(pupData.color, Colors.black, 0.4)!,
          ],
          stops: const [0.0, 0.6, 1.0],
        ).createShader(Rect.fromCircle(center: center, radius: orbR))
        ..style = PaintingStyle.fill;
      canvas.drawCircle(center, orbR, bubblePaint);

      final ringPaint = Paint()
        ..color = Colors.white.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8;
      canvas.drawOval(
        Rect.fromCenter(center: center, width: orbR * 2.4, height: orbR * 0.9),
        ringPaint,
      );
    }

    // 6. Floating Texts
    for (final item in floatingTexts) {
      final textSpan = TextSpan(
        text: item.text,
        style: TextStyle(
          fontSize: 14 * item.scale,
          fontWeight: FontWeight.w900,
          color: item.color.withValues(alpha: item.opacity.clamp(0.0, 1.0)),
          shadows: [
            Shadow(
              color: Colors.black
                  .withValues(alpha: item.opacity.clamp(0.0, 1.0) * 0.8),
              blurRadius: 4,
              offset: const Offset(1, 2),
            ),
          ],
        ),
      );
      final textPainter = TextPainter(
        text: textSpan,
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(
        canvas,
        Offset(item.x - textPainter.width / 2, item.y - textPainter.height / 2),
      );
    }
  }

  void _drawBird(Canvas canvas) {
    final birdX = engine.birdX;
    final birdY = engine.birdY;
    final size = engine.birdVisualSize;

    canvas.save();
    canvas.translate(birdX, birdY);

    // In ready state, draw a luminous idle flight aura around the champion
    if (engine.status == GameStatus.ready) {
      final auraPulse = sin(engine.readyHoverTime * 3.5);
      final auraColor = skinConfig.particleColor;

      // Soft ambient background glow
      final glowPaint = Paint()
        ..color = auraColor.withValues(alpha: 0.16 + 0.08 * auraPulse)
        ..style = PaintingStyle.fill
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10.0);
      canvas.drawCircle(Offset.zero, size * 0.55, glowPaint);

      // Radiant energy ring
      final ringPaint = Paint()
        ..color = auraColor.withValues(alpha: 0.35 + 0.15 * auraPulse)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * scale
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5);
      canvas.drawCircle(
          Offset.zero, size * (0.58 + 0.06 * auraPulse), ringPaint);
    }

    // Apply rotation
    canvas.rotate(engine.rotation);

    // Apply flap squash-and-stretch pulse
    if (engine.flapPulse != 1.0) {
      canvas.scale(engine.flapPulse, 1.0 / (engine.flapPulse * 0.95 + 0.05));
    }

    // Draw the authentic pixel-perfect sprite for this active flyer skin (identical to Aviary)
    final isClassic = skinConfig.id == BirdSkinId.classic;
    final faceOverlay = cachedFlappyFaceOverlay;
    final ui.Image? dedicatedSkinImage = skinImages?[skinConfig.id];

    final birdPaint = Paint();
    if (engine.isGhost) {
      birdPaint.color = Colors.white.withValues(alpha: 0.55);
    }

    final dstRect = Rect.fromCenter(
        center: Offset(-0.034 * size, 0.0), width: size, height: size);

    if (dedicatedSkinImage != null) {
      final srcRect = Rect.fromLTWH(0, 0, dedicatedSkinImage.width.toDouble(),
          dedicatedSkinImage.height.toDouble());
      canvas.drawImageRect(dedicatedSkinImage, srcRect, dstRect, birdPaint);
    } else if (birdImage != null) {
      final srcRect = Rect.fromLTWH(
          0, 0, birdImage!.width.toDouble(), birdImage!.height.toDouble());

      if (isClassic) {
        // Authentic classic arcade flyer directly
        canvas.drawImageRect(birdImage!, srcRect, dstRect, birdPaint);
      } else {
        // Hardware-accelerated GPU dual-pass composite (identical to Aviary):
        // 1. Tinted body plumage directly via GPU ColorFilter
        final tintPaint = Paint()
          ..colorFilter = ColorFilter.mode(
            skinConfig.shaderColor ?? skinConfig.particleColor,
            skinConfig.blendMode,
          );
        if (engine.isGhost) {
          tintPaint.color = Colors.white.withValues(alpha: 0.55);
        }

        canvas.drawImageRect(birdImage!, srcRect, dstRect, tintPaint);

        // 2. Draw authentic Flappy Bird face overlay (white eye, pupil, cyan shine, orange & red duck lips) on top!
        if (faceOverlay != null) {
          final faceSrcRect = Rect.fromLTWH(0, 0, faceOverlay.width.toDouble(),
              faceOverlay.height.toDouble());
          canvas.drawImageRect(faceOverlay, faceSrcRect, dstRect, birdPaint);
        }
      }
    } else {
      renderBirdCharacter(
        canvas,
        size,
        skinConfig,
        isGhost: engine.isGhost,
        wingAngle: sin(engine.wingCycle * pi * 2) * 0.45,
        classicImage: birdImage,
      );
    }

    // Energy Shield bubble encapsulation
    if (engine.hasShield) {
      final shieldRadius = (size + 18.0) / 2;
      final shieldPaint = Paint()
        ..color = const Color(0xFF00E5FF).withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2;
      canvas.drawCircle(Offset.zero, shieldRadius, shieldPaint);

      final glowPaint = Paint()
        ..shader = const RadialGradient(
          colors: [Color(0x2200E5FF), Color(0x5500E5FF)],
        ).createShader(
            Rect.fromCircle(center: Offset.zero, radius: shieldRadius))
        ..style = PaintingStyle.fill;
      canvas.drawCircle(Offset.zero, shieldRadius, glowPaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GameScenePainter oldDelegate) => true;
}
