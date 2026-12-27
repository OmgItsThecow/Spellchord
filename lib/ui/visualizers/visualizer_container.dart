// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/engine/guitar_voicing_solver.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/chord_spec.dart';
import '../../core/models/chord_voicing.dart';
import '../../core/models/midi_pitch.dart';
import '../../state/explorer_controller.dart';
import '../theme/dark_theme.dart';
import '../widgets/explained_control.dart';
import 'guitar_fretboard_painter.dart';
import 'piano_roll_painter.dart';

/// Lower-workspace container featuring a mode switcher between Piano Mode and
/// Guitar Mode, direct voicing/shape steppers, scale overlay toggle, active
/// chord readout, and role color legend.
class VisualizerContainer extends StatelessWidget {
  const VisualizerContainer({
    super.key,
    required this.controller,
  });

  final ExplorerController controller;

  @override
  Widget build(BuildContext context) {
    final ChordSpec? chord = controller.selectedChord;
    final ChordVoicing? pianoVoicing = controller.selectedPianoVoicing;
    final GuitarVoicing? guitarVoicing = controller.selectedGuitarVoicing;
    final int selectedIndex = controller.selectedChordIndex;
    final bool preferFlat = controller.preferFlats;
    final bool isPiano = controller.visualizerMode == VisualizerMode.piano;
    final Color primaryAccent = AppDarkTheme.accentFor(isPiano: isPiano);
    final AppStrings strings = controller.strings;
    final int guitarShapeCount =
        controller.candidateGuitarVoicingsForSelected.length;
    final int guitarShapeIdx = controller.selectedGuitarVoicingPositionIndex;

    final List<int> activeMidi = isPiano
        ? (pianoVoicing?.midiNotes ?? const <int>[])
        : (guitarVoicing?.activeMidiPitches ?? const <int>[]);

    return Container(
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppDarkTheme.cardSurface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppDarkTheme.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Header: Mode Switcher + Voicing/Shape Steppers + Fretboard Setup + Info + Legend
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: <Widget>[
              // Segmented mode switcher
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: BoxDecoration(
                    color: AppDarkTheme.bgWorkspace,
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: AppDarkTheme.borderSubtle),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      ExplainedControl(
                        controller: controller,
                        explanation: strings.pianoModeTip,
                        child: _ModeTab(
                          icon: Icons.piano_rounded,
                          label: strings.pianoModeLabel,
                          selected: isPiano,
                          accent: AppDarkTheme.pelicanPink,
                          onTap: () =>
                              controller.setVisualizerMode(VisualizerMode.piano),
                        ),
                      ),
                      const SizedBox(width: 4),
                      ExplainedControl(
                        controller: controller,
                        explanation: strings.guitarModeTip,
                        child: _ModeTab(
                          icon: Icons.grid_on_rounded,
                          label: strings.guitarModeLabel,
                          selected: !isPiano,
                          accent: AppDarkTheme.tonicColor,
                          onTap: () => controller
                              .setVisualizerMode(VisualizerMode.guitar),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Direct Piano Inversion Stepper OR Guitar Shape Stepper + Setup
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  if (isPiano && chord != null && pianoVoicing != null) ...<Widget>[
                    _StepperPill(
                      controller: controller,
                      label: strings
                          .shortInversionLabel(pianoVoicing.inversionIndex),
                      accent: primaryAccent,
                      prevTip: strings.prevInversionTip,
                      nextTip: strings.nextInversionTip,
                      onPrev: () => controller.stepInversion(selectedIndex, -1),
                      onNext: () => controller.stepInversion(selectedIndex, 1),
                    ),
                    if (chord.manualInversion != null)
                      ExplainedControl(
                        controller: controller,
                        explanation: strings.autoOptimalTip,
                        child: InkWell(
                          onTap: () =>
                              controller.setManualInversion(selectedIndex, null),
                          borderRadius: BorderRadius.circular(7),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: primaryAccent.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(
                                color: primaryAccent.withValues(alpha: 0.45),
                              ),
                            ),
                            child: Text(
                              strings.autoTag,
                              style: TextStyle(
                                color: primaryAccent,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                  if (!isPiano) ...<Widget>[
                    if (guitarShapeCount > 1)
                      _StepperPill(
                        controller: controller,
                        label: strings.guitarShapeLabel(
                          guitarShapeIdx,
                          guitarShapeCount,
                        ),
                        accent: AppDarkTheme.tonicColor,
                        prevTip: strings.prevInversionTip,
                        nextTip: strings.nextInversionTip,
                        prevKey: const ValueKey<String>('guitar_shape_prev'),
                        nextKey: const ValueKey<String>('guitar_shape_next'),
                        onPrev: () =>
                            controller.stepGuitarVoicing(selectedIndex, -1),
                        onNext: () =>
                            controller.stepGuitarVoicing(selectedIndex, 1),
                      ),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppDarkTheme.tonicColor,
                        side: BorderSide(
                          color: AppDarkTheme.tonicColor.withValues(alpha: 0.45),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      onPressed: () => _openFretboardSetupSheet(context),
                      child: Text(
                        controller.language == AppLanguage.es
                            ? 'Ajustar diapasón'
                            : 'Fretboard Setup',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  // Scale Overlay quick toggle
                  ExplainedControl(
                    controller: controller,
                    explanation: strings.improvScalesTabTip,
                    child: InkWell(
                      key: const ValueKey<String>('visualizer_scale_toggle'),
                      onTap: controller.toggleScaleOverlay,
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: controller.showScaleOverlay
                              ? AppDarkTheme.subdominantColor
                                  .withValues(alpha: 0.18)
                              : AppDarkTheme.bgWorkspace,
                          borderRadius: BorderRadius.circular(7),
                          border: Border.all(
                            color: controller.showScaleOverlay
                                ? AppDarkTheme.subdominantColor
                                : AppDarkTheme.borderSubtle,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Icon(
                              Icons.auto_awesome_rounded,
                              size: 13,
                              color: controller.showScaleOverlay
                                  ? AppDarkTheme.subdominantColor
                                  : AppDarkTheme.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              strings.scaleOverlayShortLabel,
                              style: TextStyle(
                                color: controller.showScaleOverlay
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

              // Active chord & note readout
              if (chord != null && activeMidi.isNotEmpty)
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      chord.symbol(
                        preferFlat: preferFlat,
                        activeInversion: isPiano
                            ? pianoVoicing?.inversionIndex
                            : guitarVoicing?.inversionIndex,
                      ),
                      style: const TextStyle(
                        color: AppDarkTheme.textPrimary,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      activeMidi
                          .map(
                            (int m) => MidiPitch.midiLabel(
                              m,
                              preferFlat: preferFlat,
                              includeMidiNumber: false,
                            ),
                          )
                          .join(' · '),
                      style: const TextStyle(
                        color: AppDarkTheme.textSecondary,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),

              // Color legend
              Wrap(
                spacing: 10,
                runSpacing: 4,
                children: <Widget>[
                  _LegendDot(
                    color: AppDarkTheme.rootNoteAccent(isPiano: isPiano),
                    label: strings.bassRootLegend,
                  ),
                  _LegendDot(
                    color: AppDarkTheme.accentFor(isPiano: isPiano),
                    label: strings.upperTonesLegend,
                  ),
                  _LegendDot(
                    color: AppDarkTheme.commonToneHighlight,
                    label: strings.commonToneLegend,
                  ),
                  if (controller.showScaleOverlay)
                    _LegendDot(
                      color: AppDarkTheme.subdominantColor,
                      label: strings.scaleToneLegend,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Active Visualizer Canvas
          Expanded(
            child: isPiano
                ? PianoKeyboardVisualizer(controller: controller)
                : GuitarFretboardVisualizer(controller: controller),
          ),
        ],
      ),
    );
  }

  void _openFretboardSetupSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppDarkTheme.cardSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext sheetContext) {
        return ListenableBuilder(
          listenable: controller,
          builder: (BuildContext _, Widget? __) {
            final bool isEs = controller.language == AppLanguage.es;
            final AppStrings strings = controller.strings;
            final List<int> tuning = controller.guitarTuningMidi;
            final List<bool> mask = controller.guitarStringMask;

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isEs ? 'Configuración del diapasón' : 'Fretboard Setup',
                      style: const TextStyle(
                        color: AppDarkTheme.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      strings.guitarTuningLabel,
                      style: const TextStyle(
                        color: AppDarkTheme.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: GuitarTuningPreset.all
                          .map((GuitarTuningPreset preset) {
                        final bool selected =
                            _matchingPresetName(tuning) == preset.name;
                        return ChoiceChip(
                          label: Text(preset.name),
                          selected: selected,
                          onSelected: (_) => controller
                              .applyGuitarTuningPreset(preset.openStringMidi),
                        );
                      }).toList(growable: false),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      strings.guitarMaskLabel,
                      style: const TextStyle(
                        color: AppDarkTheme.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: GuitarStringMaskPreset.presetsForSixStrings
                          .map((GuitarStringMaskPreset preset) {
                        final bool selected = _masksEqual(mask, preset.mask);
                        final String label =
                            strings.maskPresetLabel(preset.label);
                        return ChoiceChip(
                          label: Text(label),
                          selected: selected,
                          onSelected: (_) => controller
                              .applyGuitarStringMaskPreset(preset.mask),
                        );
                      }).toList(growable: false),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isEs ? 'Mástil para zurdos' : 'Left-handed fretboard',
                        style: const TextStyle(color: AppDarkTheme.textPrimary),
                      ),
                      value: controller.leftHandedFretboard,
                      onChanged: (_) => controller.toggleLeftHandedFretboard(),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  static String? _matchingPresetName(List<int> tuning) {
    for (final GuitarTuningPreset p in GuitarTuningPreset.all) {
      if (p.openStringMidi.length == tuning.length) {
        bool eq = true;
        for (int i = 0; i < tuning.length; i++) {
          if (p.openStringMidi[i] != tuning[i]) {
            eq = false;
            break;
          }
        }
        if (eq) {
          return p.name;
        }
      }
    }
    return null;
  }

  static bool _masksEqual(List<bool> a, List<bool> b) {
    if (a.length != b.length) {
      return false;
    }
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}

class _StepperPill extends StatelessWidget {
  const _StepperPill({
    required this.controller,
    required this.label,
    required this.accent,
    required this.prevTip,
    required this.nextTip,
    required this.onPrev,
    required this.onNext,
    this.prevKey,
    this.nextKey,
  });

  final ExplorerController controller;
  final String label;
  final Color accent;
  final String prevTip;
  final String nextTip;
  final VoidCallback onPrev;
  final VoidCallback onNext;
  final Key? prevKey;
  final Key? nextKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: AppDarkTheme.bgWorkspace,
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: AppDarkTheme.borderSubtle),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          ExplainedControl(
            controller: controller,
            explanation: prevTip,
            child: InkWell(
              key: prevKey,
              onTap: onPrev,
              borderRadius: BorderRadius.circular(5),
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(
                  Icons.chevron_left_rounded,
                  size: 16,
                  color: AppDarkTheme.textPrimary,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Text(
              label,
              style: TextStyle(
                color: accent,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          ExplainedControl(
            controller: controller,
            explanation: nextTip,
            child: InkWell(
              key: nextKey,
              onTap: onNext,
              borderRadius: BorderRadius.circular(5),
              child: const Padding(
                padding: EdgeInsets.all(2),
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: AppDarkTheme.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.icon,
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(7),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(7),
          border: Border.all(
            color: selected ? accent.withValues(alpha: 0.55) : Colors.transparent,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              size: 15,
              color: selected ? accent : AppDarkTheme.textSecondary,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: selected ? accent : AppDarkTheme.textSecondary,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: AppDarkTheme.textSecondary,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}
