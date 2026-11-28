import 'package:budget_buddy/core/widgets/brand_header.dart';
import 'package:budget_buddy/core/widgets/landscape/landscape_config.dart';
import 'package:budget_buddy/core/widgets/landscape/landscape_time.dart';
import 'package:budget_buddy/core/widgets/landscape/landscape_time_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('LandscapeTimeCalculator & LandscapeConfigResolver', () {
    test('maps local hours to all six phases', () {
      expect(
        LandscapeTimeCalculator.phaseForTime(DateTime(2026, 11, 27, 6, 0)),
        LandscapePhase.dawn,
      );
      expect(
        LandscapeTimeCalculator.phaseForTime(DateTime(2026, 11, 27, 9, 0)),
        LandscapePhase.morning,
      );
      expect(
        LandscapeTimeCalculator.phaseForTime(DateTime(2026, 11, 27, 12, 30)),
        LandscapePhase.noon,
      );
      expect(
        LandscapeTimeCalculator.phaseForTime(DateTime(2026, 11, 27, 15, 30)),
        LandscapePhase.afternoon,
      );
      expect(
        LandscapeTimeCalculator.phaseForTime(DateTime(2026, 11, 27, 18, 0)),
        LandscapePhase.sunset,
      );
      expect(
        LandscapeTimeCalculator.phaseForTime(DateTime(2026, 11, 27, 22, 30)),
        LandscapePhase.night,
      );
    });

    test('moves sun from left horizon through upper sky to right horizon', () {
      final dawn = LandscapeTimeCalculator.sunProgress(
        DateTime(2026, 11, 27, 6, 0),
      )!;
      final noon = LandscapeTimeCalculator.sunProgress(
        DateTime(2026, 11, 27, 12, 15),
      )!;
      final sunset = LandscapeTimeCalculator.sunProgress(
        DateTime(2026, 11, 27, 18, 30),
      )!;

      final dawnPos = LandscapeTimeCalculator.arcPosition(dawn);
      final noonPos = LandscapeTimeCalculator.arcPosition(noon);
      final sunsetPos = LandscapeTimeCalculator.arcPosition(sunset);

      expect(dawnPos.x, lessThan(noonPos.x));
      expect(noonPos.x, lessThan(sunsetPos.x));
      // Upper sky has smaller y coordinate
      expect(noonPos.y, lessThan(dawnPos.y));
      expect(noonPos.y, lessThan(sunsetPos.y));
    });

    test('replaces sun with moon and stars at night', () {
      final nightTime = DateTime(2026, 11, 27, 23, 0);
      final config = LandscapeConfigResolver.resolve(nightTime);

      expect(LandscapeTimeCalculator.sunProgress(nightTime), isNull);
      expect(config.phase, LandscapePhase.night);
      expect(config.sunVisibility, 0.0);
      expect(config.moonVisibility, 1.0);
      expect(config.starOpacity, 1.0);
    });

    test('interpolates continuously between phases', () {
      final preSunset = LandscapeConfigResolver.resolve(
        DateTime(2026, 11, 27, 17, 0),
      );
      final midSunset = LandscapeConfigResolver.resolve(
        DateTime(2026, 11, 27, 17, 30),
      );
      final sunset = LandscapeConfigResolver.resolve(
        DateTime(2026, 11, 27, 18, 0),
      );

      expect(midSunset.sunIntensity, isNot(equals(preSunset.sunIntensity)));
      expect(midSunset.sunIntensity, isNot(equals(sunset.sunIntensity)));
      expect(midSunset.skyTopColor, isNot(equals(preSunset.skyTopColor)));
    });
  });

  group('LandscapeTimeController & Widget Isolation', () {
    testWidgets('refreshes on resume and after 300 seconds', (tester) async {
      var now = DateTime(2026, 11, 27, 8, 0);
      final controller = LandscapeTimeController(clock: () => now);

      expect(controller.phase, LandscapePhase.morning);

      // Simulate 300 seconds passing
      now = DateTime(2026, 11, 27, 12, 30);
      await tester.pump(const Duration(seconds: 300));
      expect(controller.phase, LandscapePhase.noon);

      // Simulate app resume
      now = DateTime(2026, 11, 27, 22, 0);
      controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
      expect(controller.phase, LandscapePhase.night);

      controller.dispose();
    });

    testWidgets(
      'updating landscape time does not rebuild sibling financial widgets',
      (tester) async {
        final controller = LandscapeTimeController(
          autoStart: false,
          clock: () => DateTime(2026, 11, 27, 9, 0),
        );
        addTearDown(controller.dispose);

        var financialCardBuilds = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Column(
                children: [
                  EditorialHeaderBlock(
                    eyebrow: 'THỨ SÁU, 27/11/2026',
                    headline: 'Chào buổi sáng.',
                    subtitle: 'Tổng quan tài chính.',
                    landscapeTimeController: controller,
                  ),
                  Builder(
                    builder: (_) {
                      financialCardBuilds++;
                      return const Text('Số dư khả dụng: 10.000.000 ₫');
                    },
                  ),
                ],
              ),
            ),
          ),
        );

        expect(financialCardBuilds, 1);

        // Switch across phases via dev override
        controller.setDebugTimeOverride(DateTime(2026, 11, 27, 18, 0));
        await tester.pump();
        controller.setDebugTimeOverride(DateTime(2026, 11, 27, 23, 0));
        await tester.pump();

        expect(financialCardBuilds, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('renders all six phases cleanly at 320dp and 520dp', (
      tester,
    ) async {
      final times = [
        DateTime(2026, 11, 27, 6, 0),
        DateTime(2026, 11, 27, 9, 0),
        DateTime(2026, 11, 27, 12, 30),
        DateTime(2026, 11, 27, 15, 30),
        DateTime(2026, 11, 27, 18, 0),
        DateTime(2026, 11, 27, 22, 30),
      ];

      for (final width in [320.0, 520.0]) {
        for (final time in times) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: width,
                    child: LivingLandscape(height: 158, timeOverride: time),
                  ),
                ),
              ),
            ),
          );
          expect(tester.takeException(), isNull);
        }
      }
    });

    testWidgets(
      'HomeHeroHeader matches content container width and synchronizes greeting with landscape',
      (tester) async {
        final controller = LandscapeTimeController(
          autoStart: false,
          clock: () => DateTime(2026, 11, 27, 9, 0),
        );

        String greetingFor(DateTime t) {
          if (t.hour < 12) return 'Chào buổi sáng.';
          if (t.hour < 18) return 'Chào buổi chiều.';
          return 'Chào buổi tối.';
        }

        for (final width in [320.0, 520.0, 1280.0]) {
          tester.view.physicalSize = Size(width, 900);
          tester.view.devicePixelRatio = 1.0;

          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: HomeHeroHeader(
                        eyebrow: 'THỨ SÁU, 27/11/2026',
                        headline: greetingFor(controller.currentTime),
                        headlineBuilder: greetingFor,
                        subtitle: 'Tổng quan tài chính.',
                        userName: 'An',
                        landscapeTimeController: controller,
                        bottomOverlapCard: Container(
                          key: const ValueKey('hero_overlap_card'),
                          height: 140,
                          color: Colors.green,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          final landscapeRect = tester.getRect(find.byType(LivingLandscape));
          final brandRect = tester.getRect(find.byType(BrandHeader));
          final greetingRect = tester.getRect(find.text('Chào buổi sáng.'));
          final overlapCardRect = tester.getRect(
            find.byKey(const ValueKey('hero_overlap_card')),
          );

          // Hero background matches the exact content container width (never 1280dp)
          expect(landscapeRect.left, overlapCardRect.left);
          expect(landscapeRect.right, overlapCardRect.right);
          expect(brandRect.left, overlapCardRect.left);
          expect(brandRect.right, overlapCardRect.right);
          expect(landscapeRect.top, lessThanOrEqualTo(brandRect.top));
          expect(landscapeRect.bottom, greaterThan(greetingRect.bottom));
          expect(landscapeRect.bottom, greaterThan(overlapCardRect.top));
          expect(tester.takeException(), isNull);
        }

        // Greeting and landscape update in lockstep when time phase changes
        controller.setDebugTimeOverride(DateTime(2026, 11, 27, 15, 30));
        await tester.pump();
        expect(find.text('Chào buổi chiều.'), findsOneWidget);

        controller.setDebugTimeOverride(DateTime(2026, 11, 27, 22, 30));
        await tester.pump();
        expect(find.text('Chào buổi tối.'), findsOneWidget);

        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        controller.dispose();
      },
    );
  });
}
