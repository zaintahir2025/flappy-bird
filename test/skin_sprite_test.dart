import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flappy_bird/game_models.dart';
import 'package:flappy_bird/bird_face_asset.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Verify rootBundle loads all 14 bird skin images and their sizes',
      () async {
    for (final skin in BirdSkinConfig.all) {
      final data = await rootBundle.load(skin.assetPath);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final frame = await codec.getNextFrame();
      final img = frame.image;
      expect(img.width, 500, reason: '${skin.assetPath} width should be 500');
      expect(img.height, 500, reason: '${skin.assetPath} height should be 500');
    }
  });

  test('Verify flappy face overlay decodes cleanly and instantly', () async {
    final face = await getFlappyFaceOverlay();
    expect(face, isNotNull);
    expect(face!.width, 500);
    expect(face.height, 500);
  });

  test('Verify flyer tinting replaces yellow plumage for Jungle Bird',
      () async {
    final face = await getFlappyFaceOverlay();
    expect(face, isNotNull);

    final data = await rootBundle.load('images/flappybg.png');
    final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
    final frame = await codec.getNextFrame();
    final masterImage = frame.image;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder, const ui.Rect.fromLTWH(0, 0, 100, 100));
    final skin = BirdSkinConfig.jungle;
    const size = 64.0;
    final dstRect = ui.Rect.fromCenter(
        center: const ui.Offset(50, 50), width: size, height: size);
    final srcRect = ui.Rect.fromLTWH(
        0, 0, masterImage.width.toDouble(), masterImage.height.toDouble());

    final tintPaint = ui.Paint()
      ..colorFilter = ui.ColorFilter.mode(
        skin.shaderColor ?? skin.particleColor,
        skin.blendMode,
      );
    canvas.drawImageRect(masterImage, srcRect, dstRect, tintPaint);

    final faceSrcRect =
        ui.Rect.fromLTWH(0, 0, face!.width.toDouble(), face.height.toDouble());
    canvas.drawImageRect(face, faceSrcRect, dstRect, ui.Paint());

    final pic = recorder.endRecording();
    final img = await pic.toImage(100, 100);
    final byteData = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
    final bytes = byteData!.buffer.asUint8List();

    int greenCount = 0;
    int yellowCount = 0;
    for (int i = 0; i < bytes.length; i += 4) {
      final r = bytes[i];
      final g = bytes[i + 1];
      final b = bytes[i + 2];
      final a = bytes[i + 3];
      if (a > 20) {
        if (g > 100 && g > r * 1.2) greenCount++;
        if (r > 180 && g > 150 && b < 100) yellowCount++;
      }
    }

    expect(greenCount, greaterThan(3000),
        reason: 'Plumage should be predominantly green');
    expect(yellowCount, equals(0),
        reason: 'No yellow body pixels should remain');
  });
}
