import 'package:flutter/material.dart';

import '../design/app_typography.dart';
import '../design/design_tokens.dart';
import 'amount_text.dart';
import 'brand_header.dart';
import 'golden_wave_card.dart';
import 'luminous_surfaces.dart';

/// Interactive design-system showcase page for **P3.1 Shared Chromatic Material
/// System Expansion**: ambient accents, 4 premium financial card materials, and
/// 6 surface variants rendered with static layered painting inside [BbCanvasShell].
class MaterialSystemPreviewPage extends StatefulWidget {
  const MaterialSystemPreviewPage({super.key});

  @override
  State<MaterialSystemPreviewPage> createState() =>
      _MaterialSystemPreviewPageState();
}

class _MaterialSystemPreviewPageState extends State<MaterialSystemPreviewPage> {
  BbAmbientAccent _selectedAccent = BbAmbientAccent.aurora;

  /// P3-FINAL-01 dev-only recipe selector. `null` = default cool canvas.
  BbPageRecipe? _recipe;

  @override
  Widget build(BuildContext context) {
    final metrics = BbLayoutMetrics.fromWidth(MediaQuery.sizeOf(context).width);
    final bottomPad = MediaQuery.paddingOf(context).bottom + metrics.bottomPad;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: BbCanvasShell(
        recipe: _recipe,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            metrics.gutter,
            MediaQuery.paddingOf(context).top + 12,
            metrics.gutter,
            bottomPad,
          ),
          children: [
            EditorialHeaderBlock(
              eyebrow: 'DESIGN SYSTEM · P3.1',
              headline: 'Chromatic Material System',
              subtitle: 'Ambient accents, 4 premium financial card materials, and 6 shared surface variants.',
              showActions: false,
              onBack: Navigator.of(context).canPop()
                  ? () => Navigator.of(context).pop()
                  : null,
            ),
            const SizedBox(height: 18),

            // 1. Ambient Accent System
            _SectionHeading(
              title: '1. Ambient Accent System',
              subtitle: 'Restrained lighting accents over the cool canvas.',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final accent in BbAmbientAccent.values)
                  _AccentSelectorChip(
                    accent: accent,
                    selected: _selectedAccent == accent,
                    onTap: () => setState(() => _selectedAccent = accent),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ContextualAuroraSurface(
              accent: _selectedAccent,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Contextual Aurora Glass · ${BbAmbientSpec.resolve(_selectedAccent).label}',
                          style: BbTypography.label(size: 14),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _accentUsageNote(_selectedAccent),
                          style: BbTypography.subtitle(
                            size: 12.5,
                            color: BbColors.mutedStrong,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  _AccentSwatchCluster(accent: _selectedAccent),
                ],
              ),
            ),

            const SizedBox(height: 22),

            // 2. Premium Financial Card Materials
            const _SectionHeading(
              title: '2. Premium Financial Card Materials',
              subtitle: 'Directional upper-left lighting, brushed sheen, layered bevels & surface-aware foregrounds.',
            ),
            const SizedBox(height: 12),
            for (final mat in BbCardMaterial.values) ...[
              _FinancialMaterialPreviewCard(
                material: mat,
                ambientAccent: mat == BbCardMaterial.glacierPlatinum
                    ? BbAmbientAccent.aqua
                    : null,
              ),
              const SizedBox(height: 14),
            ],

            const SizedBox(height: 10),

            // 3. Six Shared Surface Variants
            const _SectionHeading(
              title: '3. Shared Surface Variants',
              subtitle: 'Hierarchical surface family with static rendering.',
            ),
            const SizedBox(height: 12),
            LuminousSignatureCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Signature Luminous',
                    style: BbTypography.label(size: 14, color: BbColors.brand),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Primary Home balance & Activity cash-flow focal surface.',
                    style: BbTypography.body(size: 12.5),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            SupportingGlassSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Supporting Glass', style: BbTypography.label(size: 14)),
                  const SizedBox(height: 4),
                  Text(
                    'Quiet frosted rows, drawers, form groups & quick-action tiles.',
                    style: BbTypography.subtitle(
                      size: 12.5,
                      color: BbColors.mutedStrong,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            InsightSurface(
              useLavender: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Insight Glass', style: BbTypography.label(size: 14)),
                  const SizedBox(height: 4),
                  Text(
                    'Analytics summaries, Buddy Plus membership & upcoming event cards.',
                    style: BbTypography.subtitle(
                      size: 12.5,
                      color: BbColors.mutedStrong,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            ContextualAuroraSurface(
              accent: BbAmbientAccent.pearl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Contextual Aurora Glass (Pearl)',
                    style: BbTypography.label(size: 14),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Contextual milestones, savings prompts & event highlight banners.',
                    style: BbTypography.subtitle(
                      size: 12.5,
                      color: BbColors.mutedStrong,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            PrimaryForestButton(
              label: 'Emerald Action CTA',
              trailingIcon: Icons.arrow_forward_rounded,
              luminousSheen: true,
              onPressed: () {},
            ),
            const SizedBox(height: 22),
            // 4. Page Atmosphere Recipes (P3-FINAL-01)
            const _SectionHeading(
              title: '4. Page Atmosphere Recipes',
              subtitle: 'Canvas, lights, ribbon and recipe surfaces. Selecting a chip re-skins this page.',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _RecipeChip(
                  label: 'Default',
                  selected: _recipe == null,
                  onTap: () => setState(() => _recipe = null),
                ),
                for (final r in BbPageRecipe.values)
                  _RecipeChip(
                    label: BbPageAtmosphere.of(r)!.label,
                    selected: _recipe == r,
                    onTap: () => setState(() => _recipe = r),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            LuminousSignatureCard(
              recipe: _recipe,
              padding: const EdgeInsets.all(16),
              child: Text(
                'Signature · ${_recipe == null ? 'Default' : BbPageAtmosphere.of(_recipe)!.label}',
                style: BbTypography.label(size: 14, color: BbColors.brand),
              ),
            ),
            const SizedBox(height: 10),
            SupportingGlassSurface(
              recipe: _recipe,
              child: Text('Supporting', style: BbTypography.label(size: 14)),
            ),
            const SizedBox(height: 10),
            InsightSurface(
              recipe: _recipe,
              child: Text('Insight', style: BbTypography.label(size: 14)),
            ),
            if (_recipe != null &&
                BbPageAtmosphere.of(_recipe)!.overrides != null) ...[
              const SizedBox(height: 10),
              RecipeHeroSurface(
                recipe: _recipe!,
                child: Text('Hero', style: BbTypography.label(size: 14)),
              ),
              const SizedBox(height: 10),
              RecipeHeroSurface(
                recipe: _recipe!,
                tone: BbRecipeHeroTone.kpi,
                child: Text('KPI 2', style: BbTypography.label(size: 14)),
              ),
              const SizedBox(height: 10),
              UtilityGlassSurface(
                recipe: _recipe,
                borderRadius: 14,
                padding: const EdgeInsets.all(13),
                child: Text('Utility row', style: BbTypography.label(size: 14)),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _accentUsageNote(BbAmbientAccent accent) {
    return switch (accent) {
      BbAmbientAccent.aqua => 'Used on primary cash-flow surfaces, balances, and calm financial utilities.',
      BbAmbientAccent.lavender => 'Used on spending insights, AI drafts, and upcoming shared event highlights.',
      BbAmbientAccent.pearl => 'Used for savings milestones, neutral focal highlights, and light metallic cards.',
      BbAmbientAccent.aurora => 'Dual aqua-lavender highlight reserved for contextual hero callouts and milestones.',
    };
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;
  final String subtitle;

  const _SectionHeading({required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: BbTypography.sectionTitle(size: 18)),
        const SizedBox(height: 2),
        Text(subtitle, style: BbTypography.subtitle(size: 12.5)),
      ],
    );
  }
}

class _AccentSelectorChip extends StatelessWidget {
  final BbAmbientAccent accent;
  final bool selected;
  final VoidCallback onTap;

  const _AccentSelectorChip({
    required this.accent,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final spec = BbAmbientSpec.resolve(accent);
    return UtilityGlassSurface(
      onTap: onTap,
      color: selected ? BbColors.emeraldActive : BbColors.glassUi,
      borderColor: selected ? BbColors.emeraldActive : spec.borderTint,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: spec.primaryBloom.withValues(alpha: 1.0),
              border: Border.all(
                color: selected ? BbColors.white : spec.borderTint,
              ),
            ),
          ),
          const SizedBox(width: 7),
          Text(
            spec.label,
            style: BbTypography.label(
              size: 12.5,
              color: selected ? BbColors.white : BbColors.inkControl,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccentSwatchCluster extends StatelessWidget {
  final BbAmbientAccent accent;
  const _AccentSwatchCluster({required this.accent});

  @override
  Widget build(BuildContext context) {
    final spec = BbAmbientSpec.resolve(accent);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _SwatchDot(color: spec.primaryBloom.withValues(alpha: 1.0)),
        const SizedBox(width: 4),
        _SwatchDot(color: spec.secondaryBloom.withValues(alpha: 1.0)),
      ],
    );
  }
}

class _SwatchDot extends StatelessWidget {
  final Color color;
  const _SwatchDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 18,
      height: 18,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(color: BbColors.white, width: 1.5),
        boxShadow: BbShadows.ui,
      ),
    );
  }
}

class _FinancialMaterialPreviewCard extends StatelessWidget {
  final BbCardMaterial material;
  final BbAmbientAccent? ambientAccent;

  const _FinancialMaterialPreviewCard({
    required this.material,
    this.ambientAccent,
  });

  @override
  Widget build(BuildContext context) {
    final spec = BbFinancialCardSpec.resolve(material);
    final roleCopy = switch (material) {
      BbCardMaterial.emeraldObsidian => ('Ví chính', true, 1499999),
      BbCardMaterial.lavenderTitanium => ('Ví điện tử', false, 1499999),
      BbCardMaterial.glacierPlatinum => ('Tài khoản', true, 1499999),
      BbCardMaterial.savingsPearl => ('Tiết kiệm', false, 1499999),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FinancialCardSurface(
          material: material,
          ambientAccent: ambientAccent,
          borderRadius: 20,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'BUDGET&BUDDY',
                          style: BbTypography.metadata(
                            size: 10.5,
                            color: spec.mutedInk,
                            weight: FontWeight.w600,
                          ).copyWith(letterSpacing: 1.15),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          roleCopy.$1,
                          style: BbTypography.label(
                            size: 18,
                            color: spec.primaryInk,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: spec.badgeBg,
                      borderRadius: BorderRadius.circular(BbRadii.pill),
                    ),
                    child: Text(
                      spec.isDarkSurface ? 'Dark Material' : 'Light Material',
                      style: BbTypography.metadata(
                        size: 10.5,
                        color: spec.badgeFg,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (roleCopy.$2)
                BbEmvChipGraphic(baseColor: spec.chipFill)
              else
                BbWalletOutlineSymbol(color: spec.primaryInk),
              const SizedBox(height: 20),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Số dư khả dụng',
                          style: BbTypography.metadata(
                            size: 11.5,
                            color: spec.mutedInk,
                            weight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        AmountText(
                          amount: roleCopy.$3,
                          style: BbTypography.secondaryAmount(
                            size: 24,
                            color: spec.primaryInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                  BbCardLeafWatermark(color: spec.watermarkColor, size: 28),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          spec.displayName,
          style: BbTypography.metadata(
            size: 12.5,
            color: BbColors.inkControl,
            weight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _RecipeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _RecipeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return UtilityGlassSurface(
      onTap: onTap,
      color: selected ? BbColors.emeraldActive : BbColors.glassUi,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
      child: Text(
        label,
        style: BbTypography.label(
          size: 12.5,
          color: selected ? BbColors.white : BbColors.inkControl,
        ),
      ),
    );
  }
}
