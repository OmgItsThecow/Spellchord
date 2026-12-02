import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/engine/guitar_voicing_solver.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/chord_spec.dart';
import '../../core/models/chord_voicing.dart';
import '../../core/models/midi_pitch.dart';
import '../../state/explorer_controller.dart';
import '../theme/dark_theme.dart';
import '../visualizers/guitar_fretboard_painter.dart';
import '../visualizers/piano_roll_painter.dart';

/// Opens a fullscreen dialog displaying every chord in the progression
/// chord-by-chord with its name and a dedicated Keyboard or Fretboard diagram.
Future<void> showProgressionFullscreenDialog({
  required BuildContext context,
  required ExplorerController controller,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => ProgressionFullscreenView(controller: controller),
    ),
  );
}

class ProgressionFullscreenView extends StatelessWidget {
  const ProgressionFullscreenView({
    super.key,
    required this.controller,
  });

  final ExplorerController controller;

  int _resolveStartFret(GuitarVoicing? voicing) {
    if (voicing == null || voicing.maxFret <= 5) {
      return 1;
    }
    final int minFret = voicing.minFret > 0 ? voicing.minFret : 1;
    return math.max(1, math.min(GuitarFretboardPainter.totalFrets - 4, minFret));
  }

  int _resolvePianoKeyCount(ChordVoicing? voicing) {
    if (voicing != null && voicing.midiNotes.length >= 2) {
      final int span = voicing.midiNotes.last - voicing.midiNotes.first;
      return math.max(15, math.min(22, span + 4));
    }
    return 15;
  }

  int _resolvePianoStartMidi(ChordVoicing? voicing, int keyCount) {
    final int spanSteps = keyCount - 1;
    int base = 48; // C3
    if (voicing != null && voicing.midiNotes.isNotEmpty) {
      final int minNote = voicing.midiNotes.first;
      final int maxNote = voicing.midiNotes.last;
      while (minNote < base && base >= 24) {
        base -= 12;
      }
      while (maxNote > base + spanSteps && base <= 84) {
        base += 12;
      }
      if (minNote < base || maxNote > base + spanSteps) {
        int shifted =
            minNote - math.max(1, (spanSteps - (maxNote - minNote)) ~/ 2);
        shifted = shifted.clamp(24, math.max(24, 127 - spanSteps));
        while (shifted > 24 && MidiPitch.isBlackKey(shifted)) {
          shifted--;
        }
        base = shifted;
      }
    }
    return base.clamp(24, math.max(24, 127 - spanSteps));
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, _) {
        final AppStrings strings = controller.strings;
        final List<ChordSpec> progression = controller.progression;
        final List<ChordVoicing> pianoVoicings = controller.pianoVoicings;
        final List<GuitarVoicing> guitarVoicings = controller.guitarVoicings;
        final bool isPiano = controller.visualizerMode == VisualizerMode.piano;
        final bool preferFlat = controller.preferFlats;
        final bool isBasic = controller.isBasicMode;
        final List<int> tuning = controller.guitarTuningMidi;
        final List<bool> mask = controller.guitarStringMask;

        return Scaffold(
          backgroundColor: AppDarkTheme.bgPrimary,
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                // Top Header Bar
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  decoration: const BoxDecoration(
                    color: AppDarkTheme.bgWorkspace,
                    border: Border(
                      bottom: BorderSide(color: AppDarkTheme.borderSubtle),
                    ),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(
                            Icons.queue_music_rounded,
                            color: AppDarkTheme.commonToneHighlight,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            strings.progressionTitle,
                            style: const TextStyle(
                              color: AppDarkTheme.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            strings.chordsCount(progression.length),
                            style: const TextStyle(
                              color: AppDarkTheme.textMuted,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          // Keyboard / Fretboard Switcher
                          Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: AppDarkTheme.bgPrimary,
                              borderRadius: BorderRadius.circular(8),
                              border:
                                  Border.all(color: AppDarkTheme.borderSubtle),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                _ModeButton(
                                  icon: Icons.piano_rounded,
                                  label: strings.pianoModeLabel,
                                  selected: isPiano,
                                  accent: AppDarkTheme.pelicanPink,
                                  onTap: () => controller
                                      .setVisualizerMode(VisualizerMode.piano),
                                ),
                                const SizedBox(width: 4),
                                _ModeButton(
                                  icon: Icons.grid_on_rounded,
                                  label: strings.guitarModeLabel,
                                  selected: !isPiano,
                                  accent: AppDarkTheme.tonicColor,
                                  onTap: () => controller
                                      .setVisualizerMode(VisualizerMode.guitar),
                                ),
                              ],
                            ),
                          ),

                          // Play All / Stop
                          _HeaderPill(
                            icon: controller.isPlayingProgression
                                ? Icons.stop_rounded
                                : Icons.play_arrow_rounded,
                            label: controller.isPlayingProgression
                                ? strings.stopPlaybackLabel
                                : strings.playAllLabel,
                            accent: controller.isPlayingProgression
                                ? AppDarkTheme.subdominantColor
                                : AppDarkTheme.commonToneHighlight,
                            onTap: controller.togglePlayProgression,
                          ),

                          // Close Fullscreen
                          _HeaderPill(
                            icon: Icons.fullscreen_exit_rounded,
                            label: strings.closeFullscreenLabel,
                            accent: AppDarkTheme.textSecondary,
                            onTap: () => Navigator.of(context).pop(),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Chord-by-Chord Illustrations Grid
                Expanded(
                  child: LayoutBuilder(
                    builder:
                        (BuildContext context, BoxConstraints constraints) {
                      final double w = constraints.maxWidth;
                      final int cols = w >= 1120
                          ? 3
                          : w >= 660
                              ? 2
                              : 1;
                      final double diagramHeight = isPiano ? 136.0 : 168.0;
                      final double cardHeight = diagramHeight + 76.0;

                      return GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          crossAxisSpacing: 14,
                          mainAxisSpacing: 14,
                          mainAxisExtent: cardHeight,
                        ),
                        itemCount: progression.length,
                        itemBuilder: (BuildContext context, int index) {
                          final ChordSpec chord = progression[index];
                          final ChordVoicing? pVoicing =
                              index < pianoVoicings.length
                                  ? pianoVoicings[index]
                                  : null;
                          final ChordVoicing? prevPVoicing = index > 0 &&
                                  (index - 1) < pianoVoicings.length
                              ? pianoVoicings[index - 1]
                              : null;
                          final GuitarVoicing? gVoicing =
                              index < guitarVoicings.length
                                  ? guitarVoicings[index]
                                  : null;
                          final Set<int> prevGuitarMidi = (index > 0 &&
                                  (index - 1) < guitarVoicings.length)
                              ? guitarVoicings[index - 1]
                                  .activeMidiPitches
                                  .toSet()
                              : const <int>{};

                          final bool isSelected =
                              controller.selectedChordIndex == index;
                          final List<int> activeMidi = isPiano
                              ? (pVoicing?.midiNotes ?? const <int>[])
                              : (gVoicing?.activeMidiPitches ?? const <int>[]);
                          final String chordName = chord.symbol(
                            preferFlat: preferFlat,
                            activeInversion: isPiano
                                ? pVoicing?.inversionIndex
                                : gVoicing?.inversionIndex,
                          );
                          final String noteReadout = activeMidi
                              .map(
                                (int m) => MidiPitch.midiLabel(
                                  m,
                                  preferFlat: preferFlat,
                                  includeMidiNumber: false,
                                ),
                              )
                              .join(' · ');

                          final Color accent = AppDarkTheme.accentFor(
                            isPiano: isPiano,
                          );

                          final int keyCount = _resolvePianoKeyCount(pVoicing);
                          final int startMidi =
                              _resolvePianoStartMidi(pVoicing, keyCount);
                          final int startFret = _resolveStartFret(gVoicing);

                          return InkWell(
                            onTap: () {
                              controller.selectChord(index);
                              controller.playSelectedChord(force: true);
                            },
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppDarkTheme.cardElevated
                                    : AppDarkTheme.cardSurface,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: isSelected
                                      ? AppDarkTheme.commonToneHighlight
                                      : AppDarkTheme.borderSubtle,
                                  width: isSelected ? 1.8 : 1.0,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: <Widget>[
                                  // Card Header: Index + Chord Name + Notes
                                  Row(
                                    children: <Widget>[
                                      Container(
                                        width: 26,
                                        height: 26,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? AppDarkTheme.commonToneHighlight
                                              : accent.withValues(alpha: 0.16),
                                          borderRadius:
                                              BorderRadius.circular(7),
                                        ),
                                        child: Text(
                                          '${index + 1}',
                                          style: TextStyle(
                                            color: isSelected
                                                ? const Color(0xFF0E1416)
                                                : accent,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: <Widget>[
                                            Text(
                                              chordName,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: AppDarkTheme.textPrimary,
                                                fontSize: 17,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            if (noteReadout.isNotEmpty)
                                              Text(
                                                noteReadout,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  color:
                                                      AppDarkTheme.textSecondary,
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Icons.volume_up_rounded,
                                        size: 18,
                                        color: isSelected
                                            ? AppDarkTheme.commonToneHighlight
                                            : AppDarkTheme.textMuted,
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),

                                  // Keyboard or Fretboard Illustration
                                  SizedBox(
                                    height: diagramHeight,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: CustomPaint(
                                        painter: isPiano
                                            ? PianoKeyboardPainter(
                                                startMidi: startMidi,
                                                keyCount: keyCount,
                                                activeVoicing: pVoicing,
                                                previousVoicing: prevPVoicing,
                                                chord: chord,
                                                preferFlat: preferFlat,
                                                isBasicMode: isBasic,
                                              )
                                            : GuitarFretboardPainter(
                                                openStringMidi: tuning,
                                                stringMask: mask,
                                                voicing: gVoicing,
                                                chord: chord,
                                                previousMidiSet: prevGuitarMidi,
                                                preferFlat: preferFlat,
                                                startFret: startFret,
                                                visibleFretCount: 5,
                                                showStringLabels: true,
                                              ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ModeButton extends StatelessWidget {
  const _ModeButton({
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
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? accent : Colors.transparent,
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
            const SizedBox(width: 5),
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

class _HeaderPill extends StatelessWidget {
  const _HeaderPill({
    required this.icon,
    required this.label,
    required this.accent,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: AppDarkTheme.cardSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: accent.withValues(alpha: 0.45)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 15, color: accent),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                color: accent,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
