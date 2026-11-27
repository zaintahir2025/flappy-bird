// Custom character rendering system for all 14 flyer skins.
// Ensures every single bird has the authentic, iconic, pixel-perfect Flappy Bird face
// (white cartoon eye, black pupil, cyan gleam, plump orange upper lip & red lower lip, black outline)
// paired with its distinctive signature plumage colors across all 14 collectible skins.

import 'dart:ui' as ui;
import 'package:flutter/material.dart';

import 'bird_face_asset.dart';
import 'game_models.dart';

/// Renders the complete flyer character for any given BirdSkinConfig.
void renderBirdCharacter(
  Canvas canvas,
  double size,
  BirdSkinConfig skinConfig, {
  double wingAngle = 0.0,
  bool isGhost = false,
  ui.Image? classicImage,
}) {
  final alpha = isGhost ? 0.55 : 1.0;

  // If a pre-decoded master image is provided, composite with authentic face overlay
  if (classicImage != null) {
    final dstRect = Rect.fromCenter(
        center: Offset(-0.034 * size, 0.0), width: size, height: size);
    final srcRect = Rect.fromLTWH(
        0, 0, classicImage.width.toDouble(), classicImage.height.toDouble());
    final paint = Paint();
    if (alpha < 1.0) {
      paint.color = Colors.white.withValues(alpha: alpha);
    }

    if (skinConfig.id == BirdSkinId.classic) {
      canvas.drawImageRect(classicImage, srcRect, dstRect, paint);
      return;
    } else {
      final tintPaint = Paint()
        ..colorFilter = ColorFilter.mode(
          skinConfig.shaderColor ?? skinConfig.particleColor,
          skinConfig.blendMode,
        );
      if (alpha < 1.0) {
        tintPaint.color = Colors.white.withValues(alpha: alpha);
      }
      canvas.drawImageRect(classicImage, srcRect, dstRect, tintPaint);

      final faceOverlay = cachedFlappyFaceOverlay;
      if (faceOverlay != null) {
        final faceSrcRect = Rect.fromLTWH(
            0, 0, faceOverlay.width.toDouble(), faceOverlay.height.toDouble());
        canvas.drawImageRect(faceOverlay, faceSrcRect, dstRect, paint);
      }
      return;
    }
  }

  // Authentic vector rendering: 100% faithful to the original retro Flappy Bird arcade art,
  // matching the exact classic face (eye, pupil, cyan shine, orange & red lips) on the skin's plumage.
  final palette = _skinPalettes[skinConfig.id] ??
      (
        primary: const Color(0xFFFEC400),
        highlight: const Color(0xFFFFF176),
        shadow: const Color(0xFFE65100),
        belly: Colors.white,
        bellyShadow: const Color(0xFFE0E0E0),
        wing: Colors.white,
        wingShadow: const Color(0xFFBDBDBD),
      );

  _drawShadedBirdBody(
    canvas,
    size,
    alpha,
    primary: palette.primary,
    highlight: palette.highlight,
    shadow: palette.shadow,
    belly: palette.belly,
    bellyShadow: palette.bellyShadow,
    wing: palette.wing,
    wingShadow: palette.wingShadow,
    wingAngle: wingAngle,
  );

  _drawClassicFace(canvas, size, alpha);
}

// =============================================================================
// COLOR PALETTES FOR ALL 14 FLYER SKINS
// =============================================================================

final Map<
    BirdSkinId,
    ({
      Color primary,
      Color highlight,
      Color shadow,
      Color belly,
      Color bellyShadow,
      Color wing,
      Color wingShadow,
    })> _skinPalettes = {
  BirdSkinId.classic: (
    primary: const Color(0xFFFEC400),
    highlight: const Color(0xFFFFF176),
    shadow: const Color(0xFFE65100),
    belly: Colors.white,
    bellyShadow: const Color(0xFFE0E0E0),
    wing: Colors.white,
    wingShadow: const Color(0xFFBDBDBD),
  ),
  BirdSkinId.bluebird: (
    primary: const Color(0xFF1E88E5),
    highlight: const Color(0xFF90CAF9),
    shadow: const Color(0xFF0D47A1),
    belly: Colors.white,
    bellyShadow: const Color(0xFFBBDEFB),
    wing: const Color(0xFF1565C0),
    wingShadow: const Color(0xFF0D47A1),
  ),
  BirdSkinId.yellowbird: (
    primary: const Color(0xFFFFD600),
    highlight: const Color(0xFFFFF59D),
    shadow: const Color(0xFFF57F17),
    belly: const Color(0xFFFFF9C4),
    bellyShadow: const Color(0xFFFFF176),
    wing: const Color(0xFFFFF59D),
    wingShadow: const Color(0xFFFBC02D),
  ),
  BirdSkinId.golden: (
    primary: const Color(0xFFFFB300),
    highlight: const Color(0xFFFFE082),
    shadow: const Color(0xFFFF8F00),
    belly: const Color(0xFFFFF9C4),
    bellyShadow: const Color(0xFFFFE082),
    wing: const Color(0xFFFFC107),
    wingShadow: const Color(0xFFFF8F00),
  ),
  BirdSkinId.jungle: (
    primary: const Color(0xFF43A047),
    highlight: const Color(0xFFA5D6A7),
    shadow: const Color(0xFF1B5E20),
    belly: const Color(0xFFE8F5E9),
    bellyShadow: const Color(0xFFC8E6C9),
    wing: const Color(0xFF2E7D32),
    wingShadow: const Color(0xFF1B5E20),
  ),
  BirdSkinId.arctic: (
    primary: const Color(0xFF00B0FF),
    highlight: const Color(0xFFE1F5FE),
    shadow: const Color(0xFF01579B),
    belly: Colors.white,
    bellyShadow: const Color(0xFFB3E5FC),
    wing: const Color(0xFF80D8FF),
    wingShadow: const Color(0xFF0288D1),
  ),
  BirdSkinId.phoenix: (
    primary: const Color(0xFFFF3D00),
    highlight: const Color(0xFFFFAB91),
    shadow: const Color(0xFFBF360C),
    belly: const Color(0xFFFFE082),
    bellyShadow: const Color(0xFFFFB74D),
    wing: const Color(0xFFFF6D00),
    wingShadow: const Color(0xFFDD2C00),
  ),
  BirdSkinId.cyber: (
    primary: const Color(0xFF00E5FF),
    highlight: const Color(0xFF84FFFF),
    shadow: const Color(0xFF00838F),
    belly: const Color(0xFFE0F7FA),
    bellyShadow: const Color(0xFF80DEEA),
    wing: const Color(0xFF00B8D4),
    wingShadow: const Color(0xFF006064),
  ),
  BirdSkinId.shadow: (
    primary: const Color(0xFF311B92),
    highlight: const Color(0xFF7E57C2),
    shadow: const Color(0xFF12005E),
    belly: const Color(0xFFD1C4E9),
    bellyShadow: const Color(0xFFB39DDB),
    wing: const Color(0xFF210068),
    wingShadow: const Color(0xFF7C4DFF),
  ),
  BirdSkinId.galaxyPhoenix: (
    primary: const Color(0xFF8E24AA),
    highlight: const Color(0xFFE1BEE7),
    shadow: const Color(0xFF4A148C),
    belly: const Color(0xFFF3E5F5),
    bellyShadow: const Color(0xFFCE93D8),
    wing: const Color(0xFF6A1B9A),
    wingShadow: const Color(0xFFAB47BC),
  ),
  BirdSkinId.thunderBird: (
    primary: const Color(0xFFFF6F00),
    highlight: const Color(0xFFFFF59D),
    shadow: const Color(0xFFE65100),
    belly: const Color(0xFFFFF9C4),
    bellyShadow: const Color(0xFFFFE082),
    wing: const Color(0xFFFF8F00),
    wingShadow: const Color(0xFFFFD600),
  ),
  BirdSkinId.dragonBird: (
    primary: const Color(0xFFC62828),
    highlight: const Color(0xFFFF8A80),
    shadow: const Color(0xFF5C0000),
    belly: const Color(0xFFFFCC80),
    bellyShadow: const Color(0xFFFFAB40),
    wing: const Color(0xFF8E0000),
    wingShadow: const Color(0xFF5C0000),
  ),
  BirdSkinId.celestialBird: (
    primary: const Color(0xFF80DEEA),
    highlight: const Color(0xFFE0F7FA),
    shadow: const Color(0xFF0097A7),
    belly: Colors.white,
    bellyShadow: const Color(0xFFE0F7FA),
    wing: const Color(0xFFE0F7FA),
    wingShadow: const Color(0xFF80DEEA),
  ),
  BirdSkinId.eternalPhoenix: (
    primary: const Color(0xFFFF6D00),
    highlight: const Color(0xFFFFE082),
    shadow: const Color(0xFFBF360C),
    belly: const Color(0xFFFFECB3),
    bellyShadow: const Color(0xFFFFD54F),
    wing: const Color(0xFFE65100),
    wingShadow: const Color(0xFFBF360C),
  ),
};

// =============================================================================
// AUTHENTIC CARTOON BODY & FACE
// =============================================================================

void _drawShadedBirdBody(
  Canvas canvas,
  double size,
  double alpha, {
  required Color primary,
  required Color highlight,
  required Color shadow,
  required Color belly,
  required Color bellyShadow,
  required Color wing,
  required Color wingShadow,
  required double wingAngle,
}) {
  final outlinePaint = Paint()
    ..color = Colors.black.withValues(alpha: alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.4 * (size / 64.0)
    ..strokeJoin = StrokeJoin.round;

  // 1. Tail Feathers (behind body)
  final tailPath = Path()
    ..moveTo(-0.24 * size, -0.02 * size)
    ..lineTo(-0.35 * size, -0.06 * size)
    ..lineTo(-0.31 * size, 0.02 * size)
    ..lineTo(-0.37 * size, 0.06 * size)
    ..lineTo(-0.25 * size, 0.10 * size)
    ..close();
  final tailPaint = Paint()
    ..color = shadow.withValues(alpha: alpha)
    ..style = PaintingStyle.fill;
  canvas.drawPath(tailPath, tailPaint);
  canvas.drawPath(tailPath, outlinePaint);

  // 2. Main Body Oval
  final bodyRect = Rect.fromCenter(
    center: Offset(-0.02 * size, 0.02 * size),
    width: 0.58 * size,
    height: 0.48 * size,
  );
  final bodyRRect = RRect.fromRectAndCorners(
    bodyRect,
    topLeft: Radius.circular(0.24 * size),
    topRight: Radius.circular(0.24 * size),
    bottomLeft: Radius.circular(0.20 * size),
    bottomRight: Radius.circular(0.22 * size),
  );
  final bodyPaint = Paint()
    ..shader = RadialGradient(
      center: const Alignment(-0.25, -0.35),
      radius: 0.85,
      colors: [
        highlight.withValues(alpha: alpha),
        primary.withValues(alpha: alpha),
        shadow.withValues(alpha: alpha),
      ],
      stops: const [0.0, 0.45, 1.0],
    ).createShader(bodyRect)
    ..style = PaintingStyle.fill;
  canvas.drawRRect(bodyRRect, bodyPaint);

  // 3. Cartoon Belly
  final bellyRect = Rect.fromCenter(
    center: Offset(0.06 * size, 0.13 * size),
    width: 0.30 * size,
    height: 0.22 * size,
  );
  final bellyRRect = RRect.fromRectAndCorners(
    bellyRect,
    topLeft: Radius.circular(0.12 * size),
    topRight: Radius.circular(0.14 * size),
    bottomLeft: Radius.circular(0.12 * size),
    bottomRight: Radius.circular(0.12 * size),
  );
  final bellyPaint = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        belly.withValues(alpha: alpha),
        bellyShadow.withValues(alpha: alpha),
      ],
    ).createShader(bellyRect)
    ..style = PaintingStyle.fill;
  canvas.drawRRect(bellyRRect, bellyPaint);
  canvas.drawRRect(bellyRRect, outlinePaint);

  // Outline the main body
  canvas.drawRRect(bodyRRect, outlinePaint);

  // 4. Articulated Flapping Wing
  canvas.save();
  final wingAnchor = Offset(-0.10 * size, 0.04 * size);
  canvas.translate(wingAnchor.dx, wingAnchor.dy);
  canvas.rotate(wingAngle);

  final wingRect =
      Rect.fromLTWH(-0.16 * size, -0.08 * size, 0.28 * size, 0.18 * size);
  final wingRRect = RRect.fromRectAndCorners(
    wingRect,
    topLeft: Radius.circular(0.09 * size),
    topRight: Radius.circular(0.14 * size),
    bottomLeft: Radius.circular(0.14 * size),
    bottomRight: Radius.circular(0.09 * size),
  );
  final wingPaint = Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        wing.withValues(alpha: alpha),
        wingShadow.withValues(alpha: alpha),
      ],
    ).createShader(wingRect)
    ..style = PaintingStyle.fill;
  canvas.drawRRect(wingRRect, wingPaint);
  canvas.drawRRect(wingRRect, outlinePaint);
  canvas.restore();
}

/// The authentic, iconic Flappy Bird face:
/// Big round white eye, jet-black pupil, bright cyan specular gleam,
/// plump orange upper duck lip, vivid red lower duck lip, black mouth line, and specular lip shine.
void _drawClassicFace(Canvas canvas, double size, double alpha) {
  // 1. Big Cartoon Eye
  final eyeCenter = Offset(0.09 * size, -0.09 * size);
  final eyeRadius = 0.085 * size;
  final whitePaint = Paint()..color = Colors.white.withValues(alpha: alpha);
  final eyeBorder = Paint()
    ..color = Colors.black.withValues(alpha: alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0 * (size / 64.0);
  canvas.drawCircle(eyeCenter, eyeRadius, whitePaint);
  canvas.drawCircle(eyeCenter, eyeRadius, eyeBorder);

  // 2. Black Pupil
  final pupilPaint = Paint()..color = Colors.black.withValues(alpha: alpha);
  canvas.drawCircle(Offset(eyeCenter.dx + 0.018 * size, eyeCenter.dy),
      0.045 * size, pupilPaint);

  // 3. Cyan Gleam
  final gleamPaint = Paint()
    ..color = const Color(0xFF00E5FF).withValues(alpha: alpha);
  canvas.drawCircle(
      Offset(eyeCenter.dx + 0.015 * size, eyeCenter.dy - 0.018 * size),
      0.018 * size,
      gleamPaint);

  // 4. Iconic Duck Lips (Orange upper lip, red lower lip)
  final upperLipPaint = Paint()
    ..color = const Color(0xFFFF9800).withValues(alpha: alpha);
  final lowerLipPaint = Paint()
    ..color = const Color(0xFFD32F2F).withValues(alpha: alpha);
  final lipBorder = Paint()
    ..color = Colors.black.withValues(alpha: alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.8 * (size / 64.0);

  // Upper lip
  final upperPath = Path()
    ..moveTo(0.04 * size, 0.02 * size)
    ..quadraticBezierTo(0.18 * size, 0.00 * size, 0.28 * size, 0.06 * size)
    ..quadraticBezierTo(0.16 * size, 0.09 * size, 0.04 * size, 0.08 * size)
    ..close();
  canvas.drawPath(upperPath, upperLipPaint);
  canvas.drawPath(upperPath, lipBorder);

  // Upper lip specular highlight
  final lipShine = Paint()
    ..color = const Color(0xFFFFE082).withValues(alpha: alpha)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4 * (size / 64.0);
  canvas.drawLine(Offset(0.08 * size, 0.03 * size),
      Offset(0.22 * size, 0.05 * size), lipShine);

  // Lower lip
  final lowerPath = Path()
    ..moveTo(0.04 * size, 0.08 * size)
    ..quadraticBezierTo(0.16 * size, 0.09 * size, 0.24 * size, 0.08 * size)
    ..quadraticBezierTo(0.16 * size, 0.15 * size, 0.04 * size, 0.14 * size)
    ..close();
  canvas.drawPath(lowerPath, lowerLipPaint);
  canvas.drawPath(lowerPath, lipBorder);
}
