import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flappy_bird/date_keys.dart';
import 'package:flappy_bird/game_models.dart';
import 'package:flappy_bird/leaderboard_model.dart';

void main() {
  group('Phase 1 (a) - DailyChallenge description and target consistency', () {
    test('Daily challenge description always matches target number', () {
      // Test over 60 consecutive days to guarantee randomness coverage
      final baseDate = DateTime(2026, 1, 1);
      for (int i = 0; i < 60; i++) {
        final date = baseDate.add(Duration(days: i));
        final challenges = DailyChallenge.generateForDate(date);

        for (final challenge in challenges) {
          if (challenge.id.startsWith('daily_score')) {
            expect(
              challenge.description,
              contains('Score ${challenge.target} points in a single flight.'),
            );
          } else if (challenge.id.startsWith('daily_gems')) {
            expect(
              challenge.description,
              contains('Collect ${challenge.target} Sky Gems across runs.'),
            );
          } else if (challenge.id.startsWith('daily_flaps')) {
            expect(
              challenge.description,
              contains('Perform ${challenge.target} wing flaps today.'),
            );
          }
        }
      }
    });
  });

  group('Phase 1 (b) - ISO-8601 weekKey and dayKey calculations', () {
    test('dayKey formats YYYY-MM-DD cleanly using UTC calendar components', () {
      expect(dayKey(DateTime(2026, 1, 5)), '2026-01-05');
      expect(dayKey(DateTime(2026, 12, 31)), '2026-12-31');
      expect(dayKey(DateTime(2024, 2, 29)), '2024-02-29'); // Leap day
    });

    test('weekKey handles year boundaries correctly per ISO-8601', () {
      // 2019-12-31 is Tuesday; week 1 of 2020 begins on Monday 2019-12-30
      expect(weekKey(DateTime(2019, 12, 31)), '2020-W01');
      expect(weekKey(DateTime(2020, 1, 1)), '2020-W01');

      // 2020-12-31 is Thursday; belongs to week 53 of 2020
      expect(weekKey(DateTime(2020, 12, 31)), '2020-W53');
      // 2021-01-01 is Friday; still in week 53 of 2020
      expect(weekKey(DateTime(2021, 1, 1)), '2020-W53');

      // 2021-12-31 is Friday; week 52 of 2021
      expect(weekKey(DateTime(2021, 12, 31)), '2021-W52');
      // 2022-01-01 is Saturday; belongs to week 52 of 2021
      expect(weekKey(DateTime(2022, 1, 1)), '2021-W52');

      // 2023-12-31 is Sunday; week 52 of 2023
      expect(weekKey(DateTime(2023, 12, 31)), '2023-W52');
      // 2024-01-01 is Monday; week 1 of 2024
      expect(weekKey(DateTime(2024, 1, 1)), '2024-W01');
    });

    test('weekKey is immune to daylight saving time (DST) shifts', () {
      // US DST Spring Forward (Sunday March 8, 2026) and Fall Back (Sunday November 1, 2026)
      final springDst = DateTime(2026, 3, 8, 2, 30);
      final fallDst = DateTime(2026, 11, 1, 1, 30);

      expect(weekKey(springDst), '2026-W10');
      expect(weekKey(fallDst), '2026-W44');

      // EU DST Spring Forward (Sunday March 29, 2026) and Fall Back (Sunday October 25, 2026)
      final euSpring = DateTime(2026, 3, 29);
      final euFall = DateTime(2026, 10, 25);

      expect(weekKey(euSpring), '2026-W13');
      expect(weekKey(euFall), '2026-W43');
    });
  });

  group('Phase 1 (e) - LeaderboardEntry model backward compatibility', () {
    test(
        'Reads legacy JSON with date field into title and sets timestampMs to 0',
        () {
      final legacyJson = {
        'name': 'RETRO_PILOT',
        'score': 45,
        'date': 'Vintage Master',
        'medal': 'Platinum',
        'skin': 'classic',
      };

      final entry = LeaderboardEntry.fromJson(legacyJson);
      expect(entry.name, 'RETRO_PILOT');
      expect(entry.score, 45);
      expect(entry.title, 'Vintage Master');
      expect(entry.timestampMs, 0);
      expect(entry.medal, 'Platinum');
    });

    test('Serializes and deserializes new title and timestampMs fields', () {
      const entry = LeaderboardEntry(
        name: 'SKYBOUND',
        score: 60,
        title: 'Grandmaster',
        timestampMs: 1774000000000,
        medal: 'Platinum',
        skin: 'eternal_phoenix',
      );

      final json = entry.toJson();
      expect(json['title'], 'Grandmaster');
      expect(json['timestampMs'], 1774000000000);

      final decoded = LeaderboardEntry.fromJson(json);
      expect(decoded.title, 'Grandmaster');
      expect(decoded.timestampMs, 1774000000000);
    });

    test('All 14 bird skin assets exist and can be loaded from rootBundle',
        () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      for (final skin in BirdSkinConfig.all) {
        final data = await rootBundle.load(skin.assetPath);
        expect(data.lengthInBytes, greaterThan(1000),
            reason: '${skin.assetPath} should have valid image data');
      }
    });
  });
}
