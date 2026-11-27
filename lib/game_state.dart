// Single source of truth for persistent game state in Flappy Bird: Skybound Edition.
import 'package:flutter/foundation.dart';

import 'audio_manager.dart';
import 'feedback.dart';
import 'game_models.dart';
import 'leaderboard_model.dart';
import 'score_storage.dart' as score_storage;

/// Holds and manages all persistent player state, currency, unlocks, quests, and settings.
class GameState extends ChangeNotifier {
  int _gems = 0;
  List<String> _unlockedSkins = ['classic'];
  List<String> _unlockedWorlds = ['sunrise_valley'];
  String _activeSkinId = 'classic';
  String _activeWorldId = 'sunrise_valley';

  List<DailyChallenge> _dailyChallenges = [];
  List<WeeklyChallenge> _weeklyChallenges = [];
  List<Achievement> _achievements = [];
  GameSettings _settings = const GameSettings();
  String _pilotName = 'PILOT';
  bool _hasConfiguredName = false;
  PlayerStats _stats = const PlayerStats();
  List<LeaderboardEntry> _leaderboard =
      List.from(LeaderboardEntry.defaultLeaderboard);
  int _bestScore = 0;

  GameState({
    int gems = 0,
    List<String>? unlockedSkins,
    List<String>? unlockedWorlds,
    String activeSkinId = 'classic',
    String activeWorldId = 'sunrise_valley',
    List<DailyChallenge>? dailyChallenges,
    List<WeeklyChallenge>? weeklyChallenges,
    List<Achievement>? achievements,
    GameSettings? settings,
    String pilotName = 'PILOT',
    bool hasConfiguredName = false,
    PlayerStats? stats,
    List<LeaderboardEntry>? leaderboard,
    int bestScore = 0,
  })  : _gems = gems,
        _unlockedSkins = unlockedSkins ?? ['classic'],
        _unlockedWorlds = unlockedWorlds ?? ['sunrise_valley'],
        _activeSkinId = activeSkinId,
        _activeWorldId = activeWorldId,
        _dailyChallenges = dailyChallenges ?? [],
        _weeklyChallenges = weeklyChallenges ?? [],
        _achievements = achievements ?? [],
        _settings = settings ?? const GameSettings(),
        _pilotName = pilotName,
        _hasConfiguredName = hasConfiguredName,
        _stats = stats ?? const PlayerStats(),
        _leaderboard =
            leaderboard ?? List.from(LeaderboardEntry.defaultLeaderboard),
        _bestScore = bestScore;

  // --- Getters ---
  int get gems => _gems;
  List<String> get unlockedSkins => List.unmodifiable(_unlockedSkins);
  List<String> get unlockedWorlds => List.unmodifiable(_unlockedWorlds);
  String get activeSkinId => _activeSkinId;
  String get activeWorldId => _activeWorldId;

  List<DailyChallenge> get dailyChallenges => _dailyChallenges;
  List<WeeklyChallenge> get weeklyChallenges => _weeklyChallenges;
  List<Achievement> get achievements => _achievements;
  GameSettings get settings => _settings;
  String get pilotName => _pilotName;
  bool get hasConfiguredName => _hasConfiguredName;
  PlayerStats get stats => _stats;
  List<LeaderboardEntry> get leaderboard => List.unmodifiable(_leaderboard);
  int get bestScore => _bestScore;

  WorldBiomeData get currentWorldData => WorldBiomeData.fromId(_activeWorldId);
  BirdSkinConfig get currentSkinConfig =>
      BirdSkinConfig.fromStringId(_activeSkinId);

  BirdSkinConfig? get nextLockedSkin {
    for (final skin in BirdSkinConfig.all) {
      if (!_unlockedSkins.contains(skin.id.name) && skin.gemCost > 0) {
        return skin;
      }
    }
    return null;
  }

  // --- Initial Data Hydration ---
  Future<void> loadAllData() async {
    try {
      final best = await score_storage.loadBestScore();
      final hasName = await score_storage.hasSavedPlayerName();
      final configured = await score_storage.loadIsNameConfigured();
      _bestScore = best;
      _hasConfiguredName = configured || hasName;
    } catch (_) {}

    try {
      final gems = await score_storage.loadTotalGems();
      final board = await score_storage.loadLeaderboard();
      final stats = await score_storage.loadPlayerStats();
      final name = await score_storage.loadLastPlayerName();
      final skins = await score_storage.loadUnlockedSkins();
      final worlds = await score_storage.loadUnlockedWorlds();
      final skinId = await score_storage.loadActiveSkin();
      final worldId = await score_storage.loadActiveWorld();
      final now = DateTime.now();
      final daily = await score_storage.loadDailyChallenges(now);
      final weekly = await score_storage.loadWeeklyChallenges(now);
      final achievements = await score_storage.loadAchievements();
      final settings = await score_storage.loadGameSettings();

      _gems = gems;
      _leaderboard = board;
      _stats = stats;
      _pilotName = name;
      _unlockedSkins = skins;
      _unlockedWorlds = worlds;
      _activeSkinId = skinId;
      _activeWorldId = worldId;
      _dailyChallenges = daily;
      _weeklyChallenges = weekly;
      _achievements = achievements;
      _settings = settings;

      GameFeedback.hapticsEnabled = settings.isHapticsEnabled;
      AudioManager.instance.setVolumes(
        musicVolume: settings.isMusicEnabled ? settings.musicVolume : 0.0,
        sfxVolume: settings.isSfxEnabled ? settings.sfxVolume : 0.0,
      );

      notifyListeners();
    } catch (_) {}
  }

  // --- Currency & Unlocks Mutations ---
  Future<void> addGems(int amount) async {
    _gems += amount;
    await score_storage.saveTotalGems(_gems);
    notifyListeners();
  }

  Future<void> setGems(int newGems) async {
    _gems = newGems;
    await score_storage.saveTotalGems(_gems);
    notifyListeners();
  }

  Future<void> setActiveSkin(String skinId) async {
    _activeSkinId = skinId;
    await score_storage.saveActiveSkin(skinId);
    notifyListeners();
  }

  Future<bool> unlockSkin(BirdSkinConfig skin) async {
    if (_gems < skin.gemCost) return false;
    _gems -= skin.gemCost;
    if (!_unlockedSkins.contains(skin.id.name)) {
      _unlockedSkins = List.from(_unlockedSkins)..add(skin.id.name);
    }
    _activeSkinId = skin.id.name;

    await score_storage.saveTotalGems(_gems);
    await score_storage.saveUnlockedSkins(_unlockedSkins);
    await score_storage.saveActiveSkin(_activeSkinId);
    notifyListeners();
    return true;
  }

  Future<void> setActiveWorld(String worldId) async {
    _activeWorldId = worldId;
    await score_storage.saveActiveWorld(worldId);
    notifyListeners();
  }

  Future<bool> unlockWorld(WorldBiomeData world) async {
    if (_gems < world.unlockGems) return false;
    _gems -= world.unlockGems;
    if (!_unlockedWorlds.contains(world.id)) {
      _unlockedWorlds = List.from(_unlockedWorlds)..add(world.id);
    }
    _activeWorldId = world.id;

    await score_storage.saveTotalGems(_gems);
    await score_storage.saveUnlockedWorlds(_unlockedWorlds);
    await score_storage.saveActiveWorld(_activeWorldId);
    notifyListeners();
    return true;
  }

  // --- Quests & Achievements Claims ---
  Future<void> claimDailyChallenge(DailyChallenge challenge) async {
    if (!challenge.isCompleted || challenge.isClaimed) return;
    challenge.isClaimed = true;
    _gems += challenge.rewardGems;

    await score_storage.saveTotalGems(_gems);
    await score_storage.saveDailyChallenges(DateTime.now(), _dailyChallenges);
    notifyListeners();
  }

  Future<void> claimWeeklyChallenge(WeeklyChallenge challenge) async {
    if (!challenge.isCompleted || challenge.isClaimed) return;
    challenge.isClaimed = true;
    _gems += challenge.rewardGems;

    await score_storage.saveTotalGems(_gems);
    await score_storage.saveWeeklyChallenges(DateTime.now(), _weeklyChallenges);
    notifyListeners();
  }

  Future<void> claimAchievement(Achievement achievement) async {
    if (!achievement.isUnlocked || achievement.isClaimed) return;
    achievement.isClaimed = true;
    _gems += achievement.rewardGems;

    await score_storage.saveTotalGems(_gems);
    await score_storage.saveAchievements(_achievements);
    notifyListeners();
  }

  // --- Settings & Player Identity ---
  Future<void> updateSettings(GameSettings newSettings,
      [String? newPilotName]) async {
    _settings = newSettings;
    if (newPilotName != null) {
      _pilotName = newPilotName;
    }

    GameFeedback.hapticsEnabled = newSettings.isHapticsEnabled;
    AudioManager.instance.setVolumes(
      musicVolume: newSettings.isMusicEnabled ? newSettings.musicVolume : 0.0,
      sfxVolume: newSettings.isSfxEnabled ? newSettings.sfxVolume : 0.0,
    );

    await score_storage.saveGameSettings(newSettings);
    if (newPilotName != null) {
      await score_storage.saveLastPlayerName(newPilotName);
    }
    notifyListeners();
  }

  Future<void> setPilotName(String name, {bool configured = true}) async {
    _pilotName = name;
    _hasConfiguredName = configured;
    await score_storage.saveLastPlayerName(name);
    await score_storage.saveIsNameConfigured(configured);
    notifyListeners();
  }

  Future<void> saveBestScore(int newBest) async {
    _bestScore = newBest;
    await score_storage.saveBestScore(newBest);
    notifyListeners();
  }

  Future<void> updatePlayerStats(PlayerStats newStats) async {
    _stats = newStats;
    await score_storage.savePlayerStats(newStats);
    notifyListeners();
  }

  Future<void> submitLeaderboardScore(LeaderboardEntry entry) async {
    final updated = List<LeaderboardEntry>.from(_leaderboard)..add(entry);
    updated.sort((a, b) => b.score.compareTo(a.score));
    _leaderboard = updated.take(10).toList();
    _pilotName = entry.name;

    await score_storage.saveLeaderboard(_leaderboard);
    await score_storage.saveLastPlayerName(entry.name);
    notifyListeners();
  }

  // --- Mission & Achievement Progress Tracking ---
  void updateMissionProgress({
    int scoreAdd = 0,
    int gemsAdd = 0,
    int flapsAdd = 0,
    int powerUpAdd = 0,
    int streakVal = 0,
    int currentScore = 0,
    void Function(Achievement)? onAchievementUnlocked,
  }) {
    for (final q in _dailyChallenges) {
      if (q.isCompleted) continue;
      if (q.id.contains('score')) q.currentProgress += scoreAdd;
      if (q.id.contains('gems')) q.currentProgress += gemsAdd;
      if (q.id.contains('flaps')) q.currentProgress += flapsAdd;
      if (q.id.contains('powerup')) q.currentProgress += powerUpAdd;
      if (q.id.contains('combo') && streakVal >= q.target) {
        q.currentProgress = q.target;
      }
    }

    for (final w in _weeklyChallenges) {
      if (w.isCompleted) continue;
      if (w.id.contains('points')) w.currentProgress += scoreAdd;
      if (w.id.contains('gems')) w.currentProgress += gemsAdd;
      if (w.id.contains('flaps')) w.currentProgress += flapsAdd;
    }

    for (final a in _achievements) {
      if (a.isUnlocked) continue;

      if (a.id == 'first_flight' && flapsAdd > 0) a.currentProgress = 1;
      if (a.id == 'sky_explorer' && currentScore >= 20) a.currentProgress = 20;
      if (a.id == 'cloud_veteran' && currentScore >= 50) a.currentProgress = 50;
      if (a.id.contains('gem_collector')) a.currentProgress += gemsAdd;
      if (a.id == 'powerup_junkie') a.currentProgress += powerUpAdd;
      if (a.id == 'combo_streak_5' && streakVal >= 5) a.currentProgress = 5;
      if (a.id == 'combo_streak_10' && streakVal >= 10) a.currentProgress = 10;
      if (a.id == 'combo_streak_15' && streakVal >= 15) a.currentProgress = 15;

      if (a.progressRatio >= 1.0 && !a.isUnlocked) {
        a.isUnlocked = true;
        onAchievementUnlocked?.call(a);
      }
    }

    notifyListeners();
  }
}
