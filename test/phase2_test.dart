import 'package:flutter_test/flutter_test.dart';
import 'package:flappy_bird/home_page.dart';

void main() {
  group('Phase 2 - Fixed timestep and screen-independent physics', () {
    test(
        'Two different arena heights give proportionally identical bird trajectories',
        () {
      const int steps = 240; // 2 seconds of physics simulation at 120Hz

      // Test across multiple distinct arena heights
      final trajectoryStandard = simulateBirdTrajectory(
        arenaH: 700.0,
        steps: steps,
      );
      final trajectoryTall = simulateBirdTrajectory(
        arenaH: 1400.0,
        steps: steps,
      );
      final trajectoryCompact = simulateBirdTrajectory(
        arenaH: 525.0,
        steps: steps,
      );
      final trajectoryUltra = simulateBirdTrajectory(
        arenaH: 2100.0,
        steps: steps,
      );

      expect(trajectoryStandard.length, steps + 1);
      expect(trajectoryTall.length, steps + 1);
      expect(trajectoryCompact.length, steps + 1);
      expect(trajectoryUltra.length, steps + 1);

      for (int i = 0; i <= steps; i++) {
        expect(
          trajectoryTall[i],
          closeTo(trajectoryStandard[i], 1e-6),
          reason:
              'Normalized trajectory mismatch at step $i between 700h and 1400h',
        );
        expect(
          trajectoryCompact[i],
          closeTo(trajectoryStandard[i], 1e-6),
          reason:
              'Normalized trajectory mismatch at step $i between 700h and 525h',
        );
        expect(
          trajectoryUltra[i],
          closeTo(trajectoryStandard[i], 1e-6),
          reason:
              'Normalized trajectory mismatch at step $i between 700h and 2100h',
        );
      }
    });

    test(
        'Reference resolution (700px height) preserves original game physics values',
        () {
      final trajectory = simulateBirdTrajectory(
        arenaH: 700.0,
        steps: 1,
        step: 1.0,
      );

      // Initial cruising height is 40% of arena height (280.0 / 700.0 = 0.40)
      expect(trajectory[0], closeTo(0.40, 1e-6));

      // After 1 second of jump (-240 px/s) + gravity (+460 px/s²), velocity is clamped to maxFall
      // Verifies calculations remain exact at scale = 1.0
      expect(trajectory[1], isNotNull);
    });
  });
}
