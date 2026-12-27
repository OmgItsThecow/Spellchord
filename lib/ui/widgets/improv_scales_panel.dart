// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/engine/improvisation_scale_engine.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/chord_spec.dart';
import '../../state/explorer_controller.dart';
import '../theme/dark_theme.dart';
import 'explained_control.dart';

/// First-class improvisation scales panel displaying overarching progression
/// scales and a chord-specific inflection. Tapping any scale card highlights
/// its notes directly on the active Piano or Guitar visualizer.
class ImprovScalesPanel extends StatelessWidget {
  const ImprovScalesPanel({
    super.key,
    required this.controller,
  });

  final ExplorerController controller;

  @override
  Widget build(BuildContext context) {
    final ImprovisationInsightResult? insight = controller.improvInsight;
    final ChordSpec? selected = controller.selectedChord;
    final AppStrings strings = controller.strings;
    final bool preferFlat = controller.preferFlats;
    final bool overlayEnabled = controller.showScaleOverlay;
    final int activeScaleIndex = controller.activeImprovScaleIndex;

    if (insight == null) {
      return const SizedBox.shrink();
    }

    final String chordSymbol =
        selected?.symbol(preferFlat: preferFlat) ?? '—';
    final int progressionCount = insight.progressionScales.length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppDarkTheme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: overlayEnabled
              ? AppDarkTheme.subdominantColor.withValues(alpha: 0.55)
              : AppDarkTheme.borderSubtle,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Icon(
                Icons.auto_awesome_rounded,
                size: 16,
                color: AppDarkTheme.subdominantColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.improvScalesTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppDarkTheme.textSecondary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              ExplainedControl(
                controller: controller,
                explanation: strings.improvScalesTabTip,
                child: InkWell(
                  onTap: controller.toggleScaleOverlay,
                  borderRadius: BorderRadius.circular(7),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: overlayEnabled
                          ? AppDarkTheme.subdominantColor
                              .withValues(alpha: 0.18)
                          : AppDarkTheme.bgWorkspace,
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color: overlayEnabled
                            ? AppDarkTheme.subdominantColor
                            : AppDarkTheme.borderSubtle,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          overlayEnabled
                              ? Icons.visibility_rounded
                              : Icons.visibility_off_rounded,
                          size: 13,
                          color: overlayEnabled
                              ? AppDarkTheme.subdominantColor
                              : AppDarkTheme.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          strings.scaleOverlayLabel,
                          style: TextStyle(
                            color: overlayEnabled
                                ? AppDarkTheme.subdominantColor
                                : AppDarkTheme.textSecondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            strings.improvScalesSubtitle,
            style: const TextStyle(
              color: AppDarkTheme.textSecondary,
              fontSize: 11.5,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    strings.overarchingScalesHeader,
                    style: const TextStyle(
                      color: AppDarkTheme.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  ...List<Widget>.generate(progressionCount, (int i) {
                    final ImprovisationScaleRecommendation rec =
                        insight.progressionScales[i];
                    final bool isActive =
                        overlayEnabled && activeScaleIndex == i;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _ScaleInsightCard(
                        recommendation: rec,
                        accent: AppDarkTheme.tonicColor,
                        isSelected: isActive,
                        onTap: () => controller.selectImprovScale(i),
                      ),
                    );
                  }),
                  const SizedBox(height: 2),
                  Text(
                    strings.selectedChordScaleHeader(chordSymbol),
                    style: const TextStyle(
                      color: AppDarkTheme.textMuted,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _ScaleInsightCard(
                    recommendation: insight.selectedChordScale,
                    accent: AppDarkTheme.borrowedColor,
                    isSelected: overlayEnabled &&
                        activeScaleIndex == progressionCount,
                    onTap: () => controller.selectImprovScale(progressionCount),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScaleInsightCard extends StatelessWidget {
  const _ScaleInsightCard({
    required this.recommendation,
    required this.accent,
    required this.isSelected,
    required this.onTap,
  });

  final ImprovisationScaleRecommendation recommendation;
  final Color accent;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(11),
        decoration: BoxDecoration(
          color: isSelected
              ? accent.withValues(alpha: 0.12)
              : AppDarkTheme.bgWorkspace,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? accent : accent.withValues(alpha: 0.30),
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    recommendation.subtitle,
                    style: TextStyle(
                      color: accent,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                Text(
                  recommendation.noteNamesSummary,
                  style: TextStyle(
                    color: accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    fontFamily: 'monospace',
                  ),
                ),
                if (isSelected)
                  Icon(
                    Icons.check_circle_rounded,
                    size: 14,
                    color: accent,
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              recommendation.title,
              style: const TextStyle(
                color: AppDarkTheme.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              recommendation.aestheticExperience,
              style: const TextStyle(
                color: AppDarkTheme.textSecondary,
                fontSize: 11.8,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
