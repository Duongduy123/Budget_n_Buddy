import 'package:budget_buddy/core/design/design_tokens.dart';
import 'package:budget_buddy/core/widgets/luminous_surfaces.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child, {Brightness brightness = Brightness.light}) {
  return MaterialApp(
    theme: ThemeData(brightness: brightness),
    home: Scaffold(body: child),
  );
}

void main() {
  group('BbPageAtmosphere recipe mapping (PAGE_ATMOSPHERE_RECIPES.md)', () {
    test('null recipe falls back to null (default behavior preserved)', () {
      expect(BbPageAtmosphere.of(null), isNull);
    });

    test('all six recipes resolve with matching enum and label', () {
      const labels = {
        BbPageRecipe.home: 'Serene Aurora',
        BbPageRecipe.activity: 'Aqua Pearl',
        BbPageRecipe.wallet: 'Aurora Aqua',
        BbPageRecipe.profile: 'Sage Porcelain',
        BbPageRecipe.event: 'Golden Horizon',
        BbPageRecipe.finance: 'Glacier Teal',
      };
      expect(BbPageRecipe.values.length, 6);
      for (final r in BbPageRecipe.values) {
        final a = BbPageAtmosphere.of(r)!;
        expect(a.recipe, r);
        expect(a.label, labels[r]);
        expect(a.lights, isNotEmpty);
      }
    });

    test('nine-color arrays match the normative matrix', () {
      // [top, mid, bottom, A, B, C, s1, s2, s3]
      const expected = <BbPageRecipe, List<int>>{
        BbPageRecipe.home: [
          0xF1F8FA,
          0xE6F1F3,
          0xE7EFF6,
          0xA6D6CD,
          0xC8AFE2,
          0xF9FFFF,
          0xF2FAFB,
          0xCBE3E7,
          0xDED4ED,
        ],
        BbPageRecipe.activity: [
          0xF7FBFC,
          0xE8F3F1,
          0xE7F1F7,
          0xA6D6CC,
          0xE6E7DB,
          0xFFFDF4,
          0xF7FCFB,
          0xBEDFDF,
          0xE6E7DB,
        ],
        BbPageRecipe.wallet: [
          0xEDF7F7,
          0xE7F0F7,
          0xF1ECF5,
          0x8FCFC2,
          0xC5A7E0,
          0xFFF8E7,
          0xF7FBFB,
          0xD0E7E8,
          0xE3D8EF,
        ],
        BbPageRecipe.profile: [
          0xF7FAF9,
          0xEDF4F1,
          0xE7F1F3,
          0xB5D9CB,
          0xE8E8D9,
          0xFFFDF6,
          0xF8FCFA,
          0xD9EBE4,
          0xE9EDE3,
        ],
        BbPageRecipe.event: [
          0xFAF8F1,
          0xEAF2EB,
          0xE7F1F3,
          0xCBE3DE,
          0xD9BC83,
          0xFFF9E9,
          0xF9FAF4,
          0xCBE3DE,
          0xEFE0C5,
        ],
        BbPageRecipe.finance: [
          0xF4F9FC,
          0xE7F2F5,
          0xE7F1F7,
          0xA9D3D9,
          0xC7DEDC,
          0xFFFFFF,
          0xF6FCFC,
          0xC5E1E5,
          0xE0EFEF,
        ],
      };
      for (final entry in expected.entries) {
        final a = BbPageAtmosphere.of(entry.key)!;
        final actual = [
          a.canvasTop,
          a.canvasMid,
          a.canvasBottom,
          a.ambientA,
          a.ambientB,
          a.ambientC,
          a.surface1,
          a.surface2,
          a.surface3,
        ].map((c) => c.toARGB32() & 0xFFFFFF).toList();
        expect(actual, entry.value, reason: entry.key.name);
      }
    });

    test('radial light layers and ribbon geometry match the spec', () {
      final home = BbPageAtmosphere.of(BbPageRecipe.home)!;
      expect(home.lights.length, 3);
      expect(home.lights.first.cx, 0.95);
      expect(home.lights.first.color.toARGB32(), 0x6BD5C1ED);
      expect(home.ribbon!.opacity, 0.15);
      expect(home.ribbon!.borderWidth, 24);

      final activity = BbPageAtmosphere.of(BbPageRecipe.activity)!;
      expect(activity.lights.length, 2);
      expect(activity.ribbon!.opacity, 0.15);

      final wallet = BbPageAtmosphere.of(BbPageRecipe.wallet)!;
      expect(wallet.lights.length, 3);
      expect(wallet.ribbon!.opacity, 0.32);
      expect(wallet.ribbon!.borderWidth, 35);
      expect(wallet.ribbon!.height, 230);
      expect(wallet.stageGlow, isNotNull);

      final profile = BbPageAtmosphere.of(BbPageRecipe.profile)!;
      expect(profile.ribbon, isNull, reason: 'Profile has no ribbon');
      expect(profile.lights.length, 3);

      expect(BbPageAtmosphere.of(BbPageRecipe.event)!.ribbon!.opacity, 0.15);
      expect(BbPageAtmosphere.of(BbPageRecipe.finance)!.ribbon!.opacity, 0.15);
    });

    test(
      'Profile and Finance review overrides are exact; others have none',
      () {
        final p = BbPageAtmosphere.of(BbPageRecipe.profile)!.overrides!;
        expect(p.hero1.toARGB32(), 0xFFF8FCFA);
        expect(p.hero2.toARGB32(), 0xFFE0EEE7);
        expect(p.insight1.toARGB32(), 0xFFF6FAF3);
        expect(p.insight2.toARGB32(), 0xFFDCE9DF);
        expect(p.support.toARGB32(), 0xFFEDF5F1);
        expect(p.utility.toARGB32(), 0xFFF2F8F6);
        expect(p.icon.toARGB32(), 0xFFD6EBE3);
        expect(
          BbPageAtmosphere.of(BbPageRecipe.profile)!.lights[0].color.toARGB32(),
          0x33A9D2C5,
        );

        final f = BbPageAtmosphere.of(BbPageRecipe.finance)!.overrides!;
        expect(f.kpi1.toARGB32(), 0xFFF5FAFC);
        expect(f.kpi2.toARGB32(), 0xFFDBE7EF);
        expect(f.kpiIcon.toARGB32(), 0xFFDBE9EF);
        expect(f.insight1.toARGB32(), 0xFFF7FBFC);
        expect(f.insight2.toARGB32(), 0xFFE0EDF2);
        expect(
          BbPageAtmosphere.of(BbPageRecipe.finance)!.lights[1].color.toARGB32(),
          0x44C6E1DC,
        );

        for (final r in [
          BbPageRecipe.home,
          BbPageRecipe.activity,
          BbPageRecipe.wallet,
          BbPageRecipe.event,
        ]) {
          expect(BbPageAtmosphere.of(r)!.overrides, isNull, reason: r.name);
        }
      },
    );
  });

  group('BbCanvasShell recipe rendering', () {
    testWidgets('default shell (no recipe) keeps the cool canvas painter', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const BbCanvasShell(child: SizedBox.expand())),
      );
      final painters = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((c) => c.painter.runtimeType.toString());
      expect(painters, contains('_CoolCanvasPainter'));
      expect(painters, isNot(contains('_PageAtmospherePainter')));
    });

    for (final r in BbPageRecipe.values) {
      testWidgets('${r.name} recipe paints the atmosphere painter', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(BbCanvasShell(recipe: r, child: const SizedBox.expand())),
        );
        final painters = tester
            .widgetList<CustomPaint>(find.byType(CustomPaint))
            .map((c) => c.painter.runtimeType.toString());
        expect(painters, contains('_PageAtmospherePainter'));
        expect(painters, isNot(contains('_CoolCanvasPainter')));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('dark mode ignores recipe (no atmosphere painter)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const BbCanvasShell(
            recipe: BbPageRecipe.wallet,
            child: SizedBox.expand(),
          ),
          brightness: Brightness.dark,
        ),
      );
      final painters = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((c) => c.painter.runtimeType.toString());
      expect(painters, isNot(contains('_PageAtmospherePainter')));
    });
  });

  group('Recipe surfaces', () {
    for (final r in BbPageRecipe.values) {
      testWidgets('${r.name}: signature/support/insight/utility render', (
        tester,
      ) async {
        await tester.pumpWidget(
          _host(
            BbCanvasShell(
              recipe: r,
              child: ListView(
                children: [
                  LuminousSignatureCard(recipe: r, child: const Text('sig')),
                  SupportingGlassSurface(recipe: r, child: const Text('sup')),
                  InsightSurface(recipe: r, child: const Text('ins')),
                  UtilityGlassSurface(recipe: r, child: const Text('uti')),
                  if (BbPageAtmosphere.of(r)!.overrides != null) ...[
                    RecipeHeroSurface(recipe: r, child: const Text('hero')),
                    RecipeHeroSurface(
                      recipe: r,
                      tone: BbRecipeHeroTone.kpi,
                      child: const Text('kpi'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
        expect(find.text('sig'), findsOneWidget);
        expect(find.text('ins'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('null recipe keeps default surfaces (no recipe painters)', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const Column(
            children: [
              LuminousSignatureCard(child: Text('sig')),
              InsightSurface(child: Text('ins')),
            ],
          ),
        ),
      );
      final painters = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((c) => c.painter.runtimeType.toString())
          .toList();
      expect(painters, contains('_SignatureSurfacePainter'));
      expect(painters, isNot(contains('_RecipeSignaturePainter')));
      expect(painters, isNot(contains('_BloomGradientPainter')));
    });

    testWidgets('RecipeHeroSurface without overrides falls back safely', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(
          const RecipeHeroSurface(
            recipe: BbPageRecipe.home,
            child: Text('fallback'),
          ),
        ),
      );
      expect(find.text('fallback'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dark mode ignores recipe on shared surfaces', (tester) async {
      await tester.pumpWidget(
        _host(
          const Column(
            children: [
              SupportingGlassSurface(
                recipe: BbPageRecipe.profile,
                child: Text('s'),
              ),
              InsightSurface(recipe: BbPageRecipe.profile, child: Text('i')),
              LuminousSignatureCard(
                recipe: BbPageRecipe.finance,
                child: Text('g'),
              ),
            ],
          ),
          brightness: Brightness.dark,
        ),
      );
      final painters = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((c) => c.painter.runtimeType.toString())
          .toList();
      expect(painters, isNot(contains('_BloomGradientPainter')));
      expect(painters, isNot(contains('_RecipeSignaturePainter')));
      expect(painters, contains('_SignatureSurfacePainter'));
    });

    testWidgets('no recipe surface adds BackdropFilter', (tester) async {
      await tester.pumpWidget(
        _host(
          BbCanvasShell(
            recipe: BbPageRecipe.profile,
            child: Column(
              children: [
                RecipeHeroSurface(
                  recipe: BbPageRecipe.profile,
                  child: const Text('h'),
                ),
                const InsightSurface(
                  recipe: BbPageRecipe.profile,
                  child: Text('i'),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.byType(BackdropFilter), findsNothing);
    });
  });
}
