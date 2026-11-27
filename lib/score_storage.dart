// Single, consolidated persistent storage implementation for Flappy Bird: Skybound Edition.
// Built on SharedPreferencesAsync with automatic fallback for test environments.

import 'dart:convert';
import 'dart:math';
import 'package:shared_preferences/shared_preferences.dart';

import 'date_keys.dart';
import 'game_models.dart';
import 'leaderboard_model.dart';

/// Storage schema version for future data migrations.
const int currentSaveVersion = 1;
const String keySaveVersion = 'flappy_save_version';

// Standard preference keys
const String keyBestScore = 'flappy_best_score';
const String keyTotalGems = 'flappy_total_gems';
const String keyLeaderboard = 'flappy_leaderboard';
const String keyPlayerStats = 'flappy_stats';
const String keyPilotName = 'flappy_pilot_name';
const String keyNameConfigured = 'flappy_name_configured';
const String keyUnlockedSkins = 'flappy_skins';
const String keyUnlockedWorlds = 'flappy_worlds';
const String keyActiveSkin = 'flappy_active_skin';
const String keyActiveWorld = 'flappy_active_world';
const String keyDailyChallenges = 'flappy_daily';
const String keyWeeklyChallenges = 'flappy_weekly';
const String keyAchievements = 'flappy_achievements';
const String keySettings = 'flappy_settings';

// Legacy keys for migration support
const String legacyKeyBestScore = 'flappy_best';
const String legacyKeyTotalGems = 'flappy_gems';
const String legacyKeyPilotName = 'flappy_name';

// --- Unified Storage Helper ---

Future<int?> _readInt(String key) async {
  try {
    final asyncPrefs = SharedPreferencesAsync();
    return await asyncPrefs.getInt(key);
  } catch (_) {
    final legacy = await SharedPreferences.getInstance();
    return legacy.getInt(key);
  }
}

Future<void> _writeInt(String key, int value) async {
  try {
    final asyncPrefs = SharedPreferencesAsync();
    await asyncPrefs.setInt(key, value);
  } catch (_) {
    final legacy = await SharedPreferences.getInstance();
    await legacy.setInt(key, value);
  }
}

Future<String?> _readString(String key) async {
  try {
    final asyncPrefs = SharedPreferencesAsync();
    return await asyncPrefs.getString(key);
  } catch (_) {
    final legacy = await SharedPreferences.getInstance();
    return legacy.getString(key);
  }
}

Future<void> _writeString(String key, String value) async {
  try {
    final asyncPrefs = SharedPreferencesAsync();
    await asyncPrefs.setString(key, value);
  } catch (_) {
    final legacy = await SharedPreferences.getInstance();
    await legacy.setString(key, value);
  }
}

Future<bool?> _readBool(String key) async {
  try {
    final asyncPrefs = SharedPreferencesAsync();
    return await asyncPrefs.getBool(key);
  } catch (_) {
    final legacy = await SharedPreferences.getInstance();
    return legacy.getBool(key);
  }
}

Future<void> _writeBool(String key, bool value) async {
  try {
    final asyncPrefs = SharedPreferencesAsync();
    await asyncPrefs.setBool(key, value);
  } catch (_) {
    final legacy = await SharedPreferences.getInstance();
    await legacy.setBool(key, value);
  }
}

Future<List<String>?> _readStringList(String key) async {
  try {
    final asyncPrefs = SharedPreferencesAsync();
    return await asyncPrefs.getStringList(key);
  } catch (_) {
    final legacy = await SharedPreferences.getInstance();
    return legacy.getStringList(key);
  }
}

Future<void> _writeStringList(String key, List<String> value) async {
  try {
    final asyncPrefs = SharedPreferencesAsync();
    await asyncPrefs.setStringList(key, value);
  } catch (_) {
    final legacy = await SharedPreferences.getInstance();
    await legacy.setStringList(key, value);
  }
}

/// Ensures the saveVersion key is present for future data migrations.
Future<void> ensureSaveVersion() async {
  try {
    final version = await _readInt(keySaveVersion);
    if (version == null) {
      await _writeInt(keySaveVersion, currentSaveVersion);
    }
  } catch (_) {}
}

// -----------------------------------------------------------------------------
// 1. BEST SCORE
// -----------------------------------------------------------------------------

Future<int> loadBestScore() async {
  try {
    final score = await _readInt(keyBestScore);
    if (score != null) return score;

    // Legacy fallback
    final legacy = await _readInt(legacyKeyBestScore);
    if (legacy != null) {
      await _writeInt(keyBestScore, legacy);
      return legacy;
    }
    final legacyStr = await _readString(legacyKeyBestScore);
    if (legacyStr != null) {
      final parsed = int.tryParse(legacyStr) ?? 0;
      await _writeInt(keyBestScore, parsed);
      return parsed;
    }
  } catch (_) {}
  return 0;
}

Future<void> saveBestScore(int score) async {
  try {
    await _writeInt(keyBestScore, score);
    await ensureSaveVersion();
  } catch (_) {}
}

// -----------------------------------------------------------------------------
// 2. SKY GEMS WALLET
// -----------------------------------------------------------------------------

Future<int> loadTotalGems() async {
  try {
    final gems = await _readInt(keyTotalGems);
    if (gems != null) return gems;

    // Legacy fallback
    final legacy = await _readInt(legacyKeyTotalGems);
    if (legacy != null) {
      await _writeInt(keyTotalGems, legacy);
      return legacy;
    }
    final legacyStr = await _readString(legacyKeyTotalGems);
    if (legacyStr != null) {
      final parsed = int.tryParse(legacyStr) ?? 0;
      await _writeInt(keyTotalGems, parsed);
      return parsed;
    }
  } catch (_) {}
  return 0;
}

Future<void> saveTotalGems(int gems) async {
  try {
    await _writeInt(keyTotalGems, max(0, gems));
    await ensureSaveVersion();
  } catch (_) {}
}

// -----------------------------------------------------------------------------
// 3. LEADERBOARD / HALL OF FAME
// -----------------------------------------------------------------------------

Future<List<LeaderboardEntry>> loadLeaderboard() async {
  try {
    final jsonStr = await _readString(keyLeaderboard);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      return LeaderboardEntry.decodeList(jsonStr);
    }
  } catch (_) {}
  return List.from(LeaderboardEntry.defaultLeaderboard);
}

Future<void> saveLeaderboard(List<LeaderboardEntry> list) async {
  try {
    await _writeString(keyLeaderboard, LeaderboardEntry.encodeList(list));
    await ensureSaveVersion();
  } catch (_) {}
}

// -----------------------------------------------------------------------------
// 4. PLAYER CAREER STATISTICS
// -----------------------------------------------------------------------------

Future<PlayerStats> loadPlayerStats() async {
  try {
    final jsonStr = await _readString(keyPlayerStats);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      return PlayerStats.fromJson(jsonDecode(jsonStr) as Map<String, dynamic>);
    }
  } catch (_) {}
  return const PlayerStats();
}

Future<void> savePlayerStats(PlayerStats stats) async {
  try {
    await _writeString(keyPlayerStats, jsonEncode(stats.toJson()));
    await ensureSaveVersion();
  } catch (_) {}
}

// -----------------------------------------------------------------------------
// 5. PILOT CALLSIGN & REGISTRATION
// -----------------------------------------------------------------------------

Future<String> loadLastPlayerName() async {
  try {
    final name = await _readString(keyPilotName);
    if (name != null && name.trim().isNotEmpty) {
      return name.trim();
    }
    final legacy = await _readString(legacyKeyPilotName);
    if (legacy != null && legacy.trim().isNotEmpty) {
      return legacy.trim();
    }
  } catch (_) {}
  return 'PILOT';
}

Future<void> saveLastPlayerName(String name) async {
  try {
    await _writeString(keyPilotName, name.trim());
    await ensureSaveVersion();
  } catch (_) {}
}

Future<bool> hasSavedPlayerName() async {
  final name = await loadLastPlayerName();
  return name.isNotEmpty && name != 'PILOT';
}

Future<bool> loadIsNameConfigured() async {
  try {
    final configured = await _readBool(keyNameConfigured);
    if (configured != null) return configured;
  } catch (_) {}
  return false;
}

Future<void> saveIsNameConfigured(bool configured) async {
  try {
    await _writeBool(keyNameConfigured, configured);
    await ensureSaveVersion();
  } catch (_) {}
}

// -----------------------------------------------------------------------------
// 6. UNLOCKED SKINS & WORLDS
// -----------------------------------------------------------------------------

Future<List<String>> loadUnlockedSkins() async {
  try {
    final list = await _readStringList(keyUnlockedSkins);
    if (list != null && list.isNotEmpty) {
      final result = List<String>.from(list);
      if (!result.contains('classic')) result.add('classic');
      return result;
    }
    final jsonStr = await _readString(keyUnlockedSkins);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      final decoded = jsonDecode(jsonStr) as List<dynamic>;
      final result = decoded.cast<String>();
      if (!result.contains('classic')) result.add('classic');
      return result;
    }
  } catch (_) {}
  return ['classic'];
}

Future<void> saveUnlockedSkins(List<String> skins) async {
  try {
    await _writeStringList(keyUnlockedSkins, skins);
    await ensureSaveVersion();
  } catch (_) {}
}

Future<List<String>> loadUnlockedWorlds() async {
  try {
    final list = await _readStringList(keyUnlockedWorlds);
    if (list != null && list.isNotEmpty) {
      final result = List<String>.from(list);
      if (!result.contains('sunrise_valley')) result.add('sunrise_valley');
      return result;
    }
    final jsonStr = await _readString(keyUnlockedWorlds);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      final decoded = jsonDecode(jsonStr) as List<dynamic>;
      final result = decoded.cast<String>();
      if (!result.contains('sunrise_valley')) result.add('sunrise_valley');
      return result;
    }
  } catch (_) {}
  return ['sunrise_valley'];
}

Future<void> saveUnlockedWorlds(List<String> worlds) async {
  try {
    await _writeStringList(keyUnlockedWorlds, worlds);
    await ensureSaveVersion();
  } catch (_) {}
}

// -----------------------------------------------------------------------------
// 7. ACTIVE EQUIPPED SKIN & WORLD
// -----------------------------------------------------------------------------

Future<String> loadActiveSkin() async {
  try {
    final skin = await _readString(keyActiveSkin);
    if (skin != null && skin.isNotEmpty) return skin;
  } catch (_) {}
  return 'classic';
}

Future<void> saveActiveSkin(String skinId) async {
  try {
    await _writeString(keyActiveSkin, skinId);
    await ensureSaveVersion();
  } catch (_) {}
}

Future<String> loadActiveWorld() async {
  try {
    final world = await _readString(keyActiveWorld);
    if (world != null && world.isNotEmpty) return world;
  } catch (_) {}
  return 'sunrise_valley';
}

Future<void> saveActiveWorld(String worldId) async {
  try {
    await _writeString(keyActiveWorld, worldId);
    await ensureSaveVersion();
  } catch (_) {}
}

// -----------------------------------------------------------------------------
// 8. DAILY & WEEKLY QUESTS
// -----------------------------------------------------------------------------

Future<List<DailyChallenge>> loadDailyChallenges(DateTime now) async {
  final dateKey = dayKey(now);
  try {
    final jsonStr = await _readString(keyDailyChallenges);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      final savedDate = map['date'] as String?;
      if (savedDate == dateKey) {
        return (map['challenges'] as List<dynamic>)
            .map((c) => DailyChallenge.fromJson(c as Map<String, dynamic>))
            .toList();
      }
    }
  } catch (_) {}

  final fresh = DailyChallenge.generateForDate(now);
  await saveDailyChallenges(now, fresh);
  return fresh;
}

Future<void> saveDailyChallenges(
    DateTime now, List<DailyChallenge> list) async {
  final dateKey = dayKey(now);
  try {
    await _writeString(
      keyDailyChallenges,
      jsonEncode({
        'date': dateKey,
        'challenges': list.map((c) => c.toJson()).toList(),
      }),
    );
    await ensureSaveVersion();
  } catch (_) {}
}

Future<List<WeeklyChallenge>> loadWeeklyChallenges(DateTime now) async {
  final currentWeekKey = weekKey(now);
  try {
    final jsonStr = await _readString(keyWeeklyChallenges);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      final map = jsonDecode(jsonStr) as Map<String, dynamic>;
      final savedWeek = map['week'] as String?;
      if (savedWeek == currentWeekKey) {
        return (map['challenges'] as List<dynamic>)
            .map((c) => WeeklyChallenge.fromJson(c as Map<String, dynamic>))
            .toList();
      }
    }
  } catch (_) {}

  final fresh = WeeklyChallenge.generateForWeek(now);
  await saveWeeklyChallenges(now, fresh);
  return fresh;
}

Future<void> saveWeeklyChallenges(
    DateTime now, List<WeeklyChallenge> list) async {
  final currentWeekKey = weekKey(now);
  try {
    await _writeString(
      keyWeeklyChallenges,
      jsonEncode({
        'week': currentWeekKey,
        'challenges': list.map((c) => c.toJson()).toList(),
      }),
    );
    await ensureSaveVersion();
  } catch (_) {}
}

// -----------------------------------------------------------------------------
// 9. CAREER ACHIEVEMENTS
// -----------------------------------------------------------------------------

Future<List<Achievement>> loadAchievements() async {
  final defaults = Achievement.initialList();
  try {
    final jsonStr = await _readString(keyAchievements);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      final list = jsonDecode(jsonStr) as List<dynamic>;
      final Map<String, Map<String, dynamic>> savedMap = {
        for (final item in list)
          (item as Map<String, dynamic>)['id'] as String: item,
      };

      for (final a in defaults) {
        if (savedMap.containsKey(a.id)) {
          final s = savedMap[a.id]!;
          a.currentProgress = (s['currentProgress'] as num?)?.toInt() ?? 0;
          a.isUnlocked = s['isUnlocked'] as bool? ?? false;
          a.isClaimed = s['isClaimed'] as bool? ?? false;
        }
      }
    }
  } catch (_) {}
  return defaults;
}

Future<void> saveAchievements(List<Achievement> list) async {
  try {
    await _writeString(
      keyAchievements,
      jsonEncode(list.map((a) => a.toJson()).toList()),
    );
    await ensureSaveVersion();
  } catch (_) {}
}

// -----------------------------------------------------------------------------
// 10. GAME SETTINGS
// -----------------------------------------------------------------------------

Future<GameSettings> loadGameSettings() async {
  try {
    final jsonStr = await _readString(keySettings);
    if (jsonStr != null && jsonStr.isNotEmpty) {
      return GameSettings.fromJson(jsonDecode(jsonStr) as Map<String, dynamic>);
    }
  } catch (_) {}
  return const GameSettings();
}

Future<void> saveGameSettings(GameSettings settings) async {
  try {
    await _writeString(keySettings, jsonEncode(settings.toJson()));
    await ensureSaveVersion();
  } catch (_) {}
}
