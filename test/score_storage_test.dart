import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flappy_bird/game_models.dart';
import 'package:flappy_bird/leaderboard_model.dart';
import 'package:flappy_bird/score_storage.dart' as score_storage;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Phase 5 - Consolidated score_storage SharedPreferencesAsync Tests',
      () {
    test('saveVersion key is initialized and verified', () async {
      await score_storage.ensureSaveVersion();
      final prefs = await SharedPreferences.getInstance();
      final version = prefs.getInt(score_storage.keySaveVersion);
      expect(version, score_storage.currentSaveVersion);
    });

    test('Best score saves and loads correctly with versioning', () async {
      expect(await score_storage.loadBestScore(), 0);

      await score_storage.saveBestScore(42);
      expect(await score_storage.loadBestScore(), 42);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt(score_storage.keyBestScore), 42);
      expect(prefs.getInt(score_storage.keySaveVersion),
          score_storage.currentSaveVersion);
    });

    test('Total gems wallet saves and loads correctly', () async {
      expect(await score_storage.loadTotalGems(), 0);

      await score_storage.saveTotalGems(150);
      expect(await score_storage.loadTotalGems(), 150);

      // Clamp negative gems to 0
      await score_storage.saveTotalGems(-10);
      expect(await score_storage.loadTotalGems(), 0);
    });

    test('Pilot name and configuration flag save and load', () async {
      expect(await score_storage.loadLastPlayerName(), 'PILOT');
      expect(await score_storage.hasSavedPlayerName(), isFalse);
      expect(await score_storage.loadIsNameConfigured(), isFalse);

      await score_storage.saveLastPlayerName('MAVERICK');
      await score_storage.saveIsNameConfigured(true);

      expect(await score_storage.loadLastPlayerName(), 'MAVERICK');
      expect(await score_storage.hasSavedPlayerName(), isTrue);
      expect(await score_storage.loadIsNameConfigured(), isTrue);
    });

    test('Skins and worlds unlock lists persist and always include defaults',
        () async {
      final defaultSkins = await score_storage.loadUnlockedSkins();
      expect(defaultSkins, contains('classic'));

      await score_storage.saveUnlockedSkins(['classic', 'phoenix']);
      final updatedSkins = await score_storage.loadUnlockedSkins();
      expect(updatedSkins, containsAll(['classic', 'phoenix']));

      final defaultWorlds = await score_storage.loadUnlockedWorlds();
      expect(defaultWorlds, contains('sunrise_valley'));

      await score_storage.saveUnlockedWorlds(['sunrise_valley', 'neon_city']);
      final updatedWorlds = await score_storage.loadUnlockedWorlds();
      expect(updatedWorlds, containsAll(['sunrise_valley', 'neon_city']));
    });

    test('Active skin and world save and load cleanly', () async {
      expect(await score_storage.loadActiveSkin(), 'classic');
      expect(await score_storage.loadActiveWorld(), 'sunrise_valley');

      await score_storage.saveActiveSkin('phoenix');
      await score_storage.saveActiveWorld('neon_city');

      expect(await score_storage.loadActiveSkin(), 'phoenix');
      expect(await score_storage.loadActiveWorld(), 'neon_city');
    });

    test('Leaderboard encodes, decodes and persists', () async {
      final initial = await score_storage.loadLeaderboard();
      expect(initial.length, greaterThanOrEqualTo(5));

      const customEntry = LeaderboardEntry(
        name: 'ACE',
        score: 99,
        title: 'Legend',
        timestampMs: 12345678,
        medal: 'Gold',
        skin: 'phoenix',
      );

      await score_storage.saveLeaderboard([customEntry]);
      final loaded = await score_storage.loadLeaderboard();
      expect(loaded.length, 1);
      expect(loaded.first.name, 'ACE');
      expect(loaded.first.score, 99);
      expect(loaded.first.title, 'Legend');
    });

    test('Settings and player stats roundtrip cleanly', () async {
      const stats = PlayerStats(
        gamesPlayed: 10,
        totalScore: 250,
        bestScore: 50,
      );
      await score_storage.savePlayerStats(stats);
      final loadedStats = await score_storage.loadPlayerStats();
      expect(loadedStats.gamesPlayed, 10);
      expect(loadedStats.totalScore, 250);
      expect(loadedStats.bestScore, 50);

      const settings = GameSettings(
        musicVolume: 0.5,
        sfxVolume: 0.8,
        isHapticsEnabled: false,
      );
      await score_storage.saveGameSettings(settings);
      final loadedSettings = await score_storage.loadGameSettings();
      expect(loadedSettings.musicVolume, 0.5);
      expect(loadedSettings.sfxVolume, 0.8);
      expect(loadedSettings.isHapticsEnabled, isFalse);
    });
  });
}
