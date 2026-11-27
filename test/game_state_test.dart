import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flappy_bird/game_models.dart';
import 'package:flappy_bird/game_state.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('GameState single source of truth tests', () {
    test('Initializes with expected defaults', () {
      final state = GameState(gems: 50);
      expect(state.gems, 50);
      expect(state.activeSkinId, 'classic');
      expect(state.activeWorldId, 'sunrise_valley');
      expect(state.unlockedSkins, contains('classic'));
      expect(state.unlockedWorlds, contains('sunrise_valley'));
      expect(state.pilotName, 'PILOT');
      expect(state.hasConfiguredName, isFalse);
    });

    test('addGems and setGems notify listeners and update value', () async {
      final state = GameState(gems: 10);
      int notificationCount = 0;
      state.addListener(() => notificationCount++);

      await state.addGems(15);
      expect(state.gems, 25);
      expect(notificationCount, 1);

      await state.setGems(100);
      expect(state.gems, 100);
      expect(notificationCount, 2);
    });

    test('unlockSkin succeeds with sufficient gems and deducts cost', () async {
      final state = GameState(gems: 250);
      int notificationCount = 0;
      state.addListener(() => notificationCount++);

      final skinToUnlock = BirdSkinConfig.all.firstWhere(
        (s) => s.gemCost > 0 && s.gemCost <= 250,
      );

      final result = await state.unlockSkin(skinToUnlock);
      expect(result, isTrue);
      expect(state.unlockedSkins, contains(skinToUnlock.id.name));
      expect(state.activeSkinId, skinToUnlock.id.name);
      expect(state.gems, 250 - skinToUnlock.gemCost);
      expect(notificationCount, 1);
    });

    test('unlockSkin fails with insufficient gems', () async {
      final state = GameState(gems: 5);
      final expensiveSkin =
          BirdSkinConfig.all.firstWhere((s) => s.gemCost > 100);

      final result = await state.unlockSkin(expensiveSkin);
      expect(result, isFalse);
      expect(state.gems, 5);
      expect(state.unlockedSkins, isNot(contains(expensiveSkin.id.name)));
    });

    test('unlockWorld succeeds with sufficient gems and deducts cost',
        () async {
      final state = GameState(gems: 500);
      int notificationCount = 0;
      state.addListener(() => notificationCount++);

      final worldToUnlock = WorldBiomeData.all.firstWhere(
        (w) => w.unlockGems > 0 && w.unlockGems <= 500,
      );

      final result = await state.unlockWorld(worldToUnlock);
      expect(result, isTrue);
      expect(state.unlockedWorlds, contains(worldToUnlock.id));
      expect(state.activeWorldId, worldToUnlock.id);
      expect(state.gems, 500 - worldToUnlock.unlockGems);
      expect(notificationCount, 1);
    });

    test('unlockWorld fails with insufficient gems', () async {
      final state = GameState(gems: 10);
      final expensiveWorld =
          WorldBiomeData.all.firstWhere((w) => w.unlockGems > 50);

      final result = await state.unlockWorld(expensiveWorld);
      expect(result, isFalse);
      expect(state.gems, 10);
      expect(state.unlockedWorlds, isNot(contains(expensiveWorld.id)));
    });

    test('claimDailyChallenge adds gems and marks challenge as claimed',
        () async {
      final challenge = DailyChallenge(
        id: 'daily_score_1',
        title: 'Score Hunter',
        description: 'Score 10 points',
        target: 10,
        currentProgress: 10,
        rewardGems: 25,
        isClaimed: false,
      );

      final state = GameState(
        gems: 10,
        dailyChallenges: [challenge],
      );

      int notificationCount = 0;
      state.addListener(() => notificationCount++);

      await state.claimDailyChallenge(challenge);

      expect(challenge.isClaimed, isTrue);
      expect(state.gems, 35);
      expect(notificationCount, 1);

      // Re-claiming should have no effect
      await state.claimDailyChallenge(challenge);
      expect(state.gems, 35);
      expect(notificationCount, 1);
    });

    test('updateMissionProgress updates daily, weekly and achievement progress',
        () {
      final daily = DailyChallenge(
        id: 'daily_score_1',
        title: 'Score Hunter',
        description: 'Score 10 points',
        target: 10,
        currentProgress: 0,
        rewardGems: 25,
      );
      final weekly = WeeklyChallenge(
        id: 'weekly_points_1',
        title: 'Sky Legend',
        description: 'Score 100 points',
        target: 100,
        currentProgress: 0,
        rewardGems: 100,
      );
      final achievement = Achievement(
        id: 'first_flight',
        title: 'First Flight',
        description: 'Flap wings once',
        rewardGems: 10,
        category: AchievementCategory.flightMaster,
        target: 1,
        currentProgress: 0,
        icon: Icons.flight_takeoff_rounded,
      );

      final state = GameState(
        dailyChallenges: [daily],
        weeklyChallenges: [weekly],
        achievements: [achievement],
      );

      Achievement? unlockedAch;
      state.updateMissionProgress(
        scoreAdd: 5,
        flapsAdd: 1,
        onAchievementUnlocked: (a) => unlockedAch = a,
      );

      expect(daily.currentProgress, 5);
      expect(weekly.currentProgress, 5);
      expect(achievement.currentProgress, 1);
      expect(achievement.isUnlocked, isTrue);
      expect(unlockedAch?.id, 'first_flight');
    });
  });
}
