// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/audio/chord_synthesizer.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/midi_pitch.dart';
import '../../core/models/scale_mode.dart';
import '../../services/update_checker_service.dart';
import '../../state/explorer_controller.dart';
import '../theme/dark_theme.dart';
import 'explained_control.dart';
import 'glossary_sheet.dart';
import 'save_preset_dialog.dart';

/// Opens the Mix & Accompaniment options sheet (Play All/Stop, BPM, Loop,
/// Arpeggio mode, and Arpeggio style).
void showMixAccompanimentSheet(
  BuildContext context,
  ExplorerController controller,
) {
  final bool isEs = controller.language == AppLanguage.es;
  final AppStrings strings = controller.strings;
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
          final bool isPlaying = controller.isPlayingProgression;
          final Color playAccent = isPlaying
              ? AppDarkTheme.subdominantColor
              : AppDarkTheme.borrowedColor;
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        isEs ? 'Mezcla y acompañamiento' : 'Mix & Accompaniment',
                        style: const TextStyle(
                          color: AppDarkTheme.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${controller.bpm} BPM',
                        style: const TextStyle(
                          color: AppDarkTheme.tonicColor,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: playAccent.withValues(alpha: 0.18),
                        foregroundColor: playAccent,
                        side: BorderSide(
                          color: playAccent.withValues(alpha: 0.6),
                        ),
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: controller.togglePlayProgression,
                      icon: Icon(
                        isPlaying
                            ? Icons.stop_rounded
                            : Icons.play_arrow_rounded,
                        size: 20,
                      ),
                      label: Text(
                        isPlaying
                            ? strings.stopPlaybackLabel
                            : strings.playAllLabel,
                        style: const TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Slider(
                    value: controller.bpm.toDouble(),
                    min: 50,
                    max: 160,
                    divisions: 22,
                    label: '${controller.bpm} BPM',
                    onChanged: (double v) => controller.setBpm(v.round()),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      isEs ? 'Repetir en bucle' : 'Loop playback',
                      style: const TextStyle(color: AppDarkTheme.textPrimary),
                    ),
                    value: controller.loopPlayback,
                    onChanged: (_) => controller.toggleLoopPlayback(),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      isEs ? 'Modo arpegio' : 'Arpeggio mode',
                      style: const TextStyle(color: AppDarkTheme.textPrimary),
                    ),
                    value: controller.arpeggioMode,
                    onChanged: (_) => controller.toggleArpeggioMode(),
                  ),
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      isEs ? 'Estilo de arpegio' : 'Arpeggio style',
                      style: const TextStyle(color: AppDarkTheme.textPrimary),
                    ),
                    trailing: OutlinedButton(
                      onPressed: () {
                        final List<ArpeggioPattern> values =
                            ArpeggioPattern.values;
                        final int nextIndex =
                            (values.indexOf(controller.arpeggioPattern) + 1) %
                                values.length;
                        controller.setArpeggioPattern(values[nextIndex]);
                      },
                      child: Text(
                        switch (controller.arpeggioPattern) {
                          ArpeggioPattern.up => isEs ? 'Subiendo' : 'Up',
                          ArpeggioPattern.down => isEs ? 'Bajando' : 'Down',
                          ArpeggioPattern.upDown =>
                            isEs ? 'Sube-Baja' : 'Up-Down',
                          ArpeggioPattern.downUp =>
                            isEs ? 'Baja-Sube' : 'Down-Up',
                          ArpeggioPattern.upUp => isEs ? 'Sube-Sube' : 'Up-Up',
                          ArpeggioPattern.downDown =>
                            isEs ? 'Baja-Baja' : 'Down-Down',
                          ArpeggioPattern.random =>
                            isEs ? 'Aleatorio' : 'Random',
                        },
                      ),
                    ),
                  ),
                  if (controller.isCowdrumsInstalled) ...<Widget>[
                    const SizedBox(height: 6),
                    const Divider(color: AppDarkTheme.borderSubtle),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          isEs
                              ? 'Batería CowDrums'
                              : 'CowDrums Accompaniment',
                          style: const TextStyle(
                            color: AppDarkTheme.pelicanPink,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          isEs ? 'Conectado' : 'Linked',
                          style: const TextStyle(
                            color: AppDarkTheme.tonicColor,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isEs ? 'Activar batería' : 'Enable drums',
                        style: const TextStyle(color: AppDarkTheme.textPrimary),
                      ),
                      value: controller.drumsEnabled,
                      onChanged: (_) => controller.toggleDrumsEnabled(),
                    ),
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isEs ? 'Ritmo' : 'Drum groove',
                        style: const TextStyle(color: AppDarkTheme.textPrimary),
                      ),
                      trailing: OutlinedButton(
                        onPressed: controller.cycleCowdrumsGroove,
                        child: Text(controller.cowdrumsGroove.name),
                      ),
                    ),
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isEs ? 'Batería' : 'Drum kit',
                        style: const TextStyle(color: AppDarkTheme.textPrimary),
                      ),
                      trailing: OutlinedButton(
                        onPressed: controller.cycleCowdrumsKit,
                        child: Text(controller.cowdrumsKit.displayName),
                      ),
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          isEs ? 'Volumen de batería' : 'Drum volume',
                          style: const TextStyle(
                            color: AppDarkTheme.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                        Text(
                          '${(controller.drumVolume * 100).round()}%',
                          style: const TextStyle(
                            color: AppDarkTheme.tonicColor,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: controller.drumVolume,
                      min: 0.0,
                      max: 1.0,
                      divisions: 20,
                      onChanged: controller.setDrumVolume,
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

/// Minimalist top header + two large context buttons (Key & Harmony, Presets)
/// that house configuration inside clean sheets instead of cluttering the bar.
class KeyCenterBar extends StatelessWidget {
  const KeyCenterBar({
    super.key,
    required this.controller,
  });

  final ExplorerController controller;

  @override
  Widget build(BuildContext context) {
    final bool preferFlat = controller.preferFlats;
    final int activeTonic = controller.activeKeyTonicPc;
    final ScaleMode activeMode = controller.activeKeyMode;
    final bool isLocked = controller.isKeyLocked;
    final bool isBasic = controller.isBasicMode;
    final AppStrings strings = controller.strings;
    final bool isEs = controller.language == AppLanguage.es;
    final bool isPiano = controller.visualizerMode == VisualizerMode.piano;
    final Color accent = AppDarkTheme.accentFor(isPiano: isPiano);

    final ScaleMode displayMode = isBasic
        ? (activeMode.isMinorFamily ? ScaleMode.aeolian : ScaleMode.ionian)
        : activeMode;
    final String tonicName =
        MidiPitch.pitchClassName(activeTonic, preferFlat: preferFlat);
    final String modeName =
        isBasic ? strings.basicScaleLabel(displayMode) : displayMode.label;

    final String? activePreset = controller.activePresetName;
    final String presetDisplay = activePreset == null
        ? (isEs ? 'Personalizado' : 'Custom')
        : (controller.isUserPreset(activePreset)
            ? activePreset
            : strings.presetDisplayName(activePreset));

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      decoration: const BoxDecoration(
        color: AppDarkTheme.bgWorkspace,
        border: Border(
          bottom: BorderSide(color: AppDarkTheme.borderSubtle),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 1. Slim Header: Brand + [Basic | Advanced] + [•••]
          Row(
            children: <Widget>[
              Image.asset(
                'assets/icon/app_icon.png',
                width: 34,
                height: 34,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  strings.appTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppDarkTheme.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.all(2.5),
                decoration: BoxDecoration(
                  color: AppDarkTheme.cardSurface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppDarkTheme.borderSubtle),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    ExplainedControl(
                      controller: controller,
                      explanation: strings.switchToBasicTip,
                      child: _ModeSwitchPill(
                        label: strings.basicModeLabel,
                        selected: isBasic,
                        accent: accent,
                        onTap: () =>
                            controller.setComplexityMode(ComplexityMode.basic),
                      ),
                    ),
                    const SizedBox(width: 2),
                    ExplainedControl(
                      controller: controller,
                      explanation: strings.switchToAdvancedTip,
                      child: _ModeSwitchPill(
                        label: strings.advancedModeLabel,
                        selected: !isBasic,
                        accent: isPiano
                            ? AppDarkTheme.tonicColor
                            : AppDarkTheme.pelicanPink,
                        onTap: () => controller
                            .setComplexityMode(ComplexityMode.advanced),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              ExplainedControl(
                controller: controller,
                explanation: isEs
                    ? 'Abrir sonido, idioma, glosario y actualizaciones.'
                    : 'Open sound, language, glossary, and updates.',
                child: InkWell(
                  onTap: () => _openMoreSheet(context),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: AppDarkTheme.cardSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppDarkTheme.borderSubtle),
                    ),
                    child: const Icon(
                      Icons.more_horiz_rounded,
                      size: 18,
                      color: AppDarkTheme.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // 2. Two Big Context Buttons: Key & Harmony  |  Presets
          Row(
            children: <Widget>[
              Expanded(
                child: ExplainedControl(
                  controller: controller,
                  explanation: strings.keyRootTip,
                  child: _BigContextButton(
                    caption: isEs ? 'Tonalidad' : 'Key',
                    value: '$tonicName $modeName',
                    accent: isLocked ? AppDarkTheme.subdominantColor : accent,
                    trailingIcon: (!isBasic && isLocked)
                        ? Icons.lock_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    onTap: () => _openKeyHarmonySheet(context),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ExplainedControl(
                  controller: controller,
                  explanation: strings.presetTip,
                  child: _BigContextButton(
                    caption: isEs ? 'Progresión' : 'Preset',
                    value: presetDisplay,
                    accent: AppDarkTheme.textPrimary,
                    trailingIcon: Icons.keyboard_arrow_down_rounded,
                    onTap: () => _openPresetsSheet(context),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openMoreSheet(BuildContext context) {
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
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isEs ? 'Opciones' : 'Options',
                      style: const TextStyle(
                        color: AppDarkTheme.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      secondary: Icon(
                        controller.soundEnabled
                            ? Icons.volume_up_rounded
                            : Icons.volume_off_rounded,
                        color: controller.soundEnabled
                            ? AppDarkTheme.tonicColor
                            : AppDarkTheme.textMuted,
                      ),
                      title: Text(
                        isEs ? 'Sonido' : 'Sound',
                        style: const TextStyle(color: AppDarkTheme.textPrimary),
                      ),
                      value: controller.soundEnabled,
                      onChanged: (_) => controller.toggleSound(),
                    ),
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isEs ? 'Idioma' : 'Language',
                        style: const TextStyle(color: AppDarkTheme.textPrimary),
                      ),
                      trailing: OutlinedButton(
                        onPressed: controller.toggleLanguage,
                        child: Text(isEs ? 'Español' : 'English'),
                      ),
                    ),
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isEs
                            ? 'Mostrar números romanos'
                            : 'Show Roman numerals',
                        style: const TextStyle(color: AppDarkTheme.textPrimary),
                      ),
                      value: controller.showRomanNumerals,
                      onChanged: (_) => controller.toggleShowRomanNumerals(),
                    ),
                    const Divider(color: AppDarkTheme.borderSubtle),
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isEs ? 'Glosario musical' : 'Musical Glossary',
                        style: const TextStyle(
                          color: AppDarkTheme.tonicColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        isEs
                            ? 'Definiciones de los términos usados en la app'
                            : 'Definitions of harmonic terms used in the app',
                        style: const TextStyle(
                          color: AppDarkTheme.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        showMusicalGlossarySheet(context, controller);
                      },
                    ),
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        isEs ? 'Buscar actualizaciones' : 'Check for Updates',
                        style: const TextStyle(color: AppDarkTheme.textPrimary),
                      ),
                      onTap: () {
                        Navigator.of(sheetContext).pop();
                        _checkForUpdates(context, strings);
                      },
                    ),
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        controller.isCowdrumsInstalled
                            ? (isEs
                                ? 'CowDrums conectado'
                                : 'CowDrums linked')
                            : (isEs
                                ? 'Integración con CowDrums'
                                : 'CowDrums integration'),
                        style: TextStyle(
                          color: controller.isCowdrumsInstalled
                              ? AppDarkTheme.tonicColor
                              : AppDarkTheme.textSecondary,
                          fontWeight: controller.isCowdrumsInstalled
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                      subtitle: Text(
                        controller.isCowdrumsInstalled
                            ? (isEs
                                ? 'Disponible en Mezcla y acompañamiento'
                                : 'Available inside Mix & Accompaniment')
                            : (isEs
                                ? 'Instala CowDrums para desbloquear acompañamiento de batería · Toca para verificar'
                                : 'Install CowDrums to unlock drum accompaniment · Tap to recheck'),
                        style: const TextStyle(
                          color: AppDarkTheme.textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                      onTap: () => controller.recheckCowdrumsInstalled(),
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

  void _openKeyHarmonySheet(BuildContext context) {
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
            final bool isBasic = controller.isBasicMode;
            final bool preferFlat = controller.preferFlats;
            final int activeTonic = controller.activeKeyTonicPc;
            final ScaleMode activeMode = controller.activeKeyMode;
            final ScaleMode selectedMode = isBasic
                ? (activeMode.isMinorFamily
                    ? ScaleMode.aeolian
                    : ScaleMode.ionian)
                : activeMode;
            final List<ScaleMode> availableModes = isBasic
                ? const <ScaleMode>[ScaleMode.ionian, ScaleMode.aeolian]
                : ScaleMode.values;
            final AppStrings strings = controller.strings;

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isEs ? 'Tonalidad y armonía' : 'Key & Harmony',
                      style: const TextStyle(
                        color: AppDarkTheme.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      isEs ? 'Nota raíz' : 'Root Note',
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
                      children: List<Widget>.generate(12, (int pc) {
                        final bool selected = pc == activeTonic;
                        final String name = MidiPitch.pitchClassName(
                          pc,
                          preferFlat: preferFlat,
                        );
                        return ChoiceChip(
                          label: Text(name),
                          selected: selected,
                          onSelected: (_) =>
                              controller.setLockedKey(pc, selectedMode),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isEs ? 'Escala / Modo' : 'Scale / Mode',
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
                      children: availableModes.map((ScaleMode mode) {
                        final bool selected = mode == selectedMode;
                        final String label = isBasic
                            ? strings.basicScaleLabel(mode)
                            : mode.label;
                        return ChoiceChip(
                          label: Text(label),
                          selected: selected,
                          onSelected: (_) =>
                              controller.setLockedKey(activeTonic, mode),
                        );
                      }).toList(growable: false),
                    ),
                    if (!isBasic) ...<Widget>[
                      const SizedBox(height: 12),
                      SwitchListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        secondary: Icon(
                          controller.isKeyLocked
                              ? Icons.lock_rounded
                              : Icons.lock_open_rounded,
                          color: controller.isKeyLocked
                              ? AppDarkTheme.subdominantColor
                              : AppDarkTheme.textMuted,
                        ),
                        title: Text(
                          isEs ? 'Bloquear tonalidad' : 'Lock Key',
                          style:
                              const TextStyle(color: AppDarkTheme.textPrimary),
                        ),
                        value: controller.isKeyLocked,
                        onChanged: (_) => controller.toggleKeyLock(),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton(
                          onPressed: controller.resetAllInversionsToOptimal,
                          child: Text(
                            strings.optimalVlLabel(
                              controller.totalProgressionSemitoneCost,
                              isBasic: false,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openPresetsSheet(BuildContext context) {
    PresetCategory selectedCategory = PresetCategory.all;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppDarkTheme.cardSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext sheetContext) {
        return StatefulBuilder(
          builder: (BuildContext _, StateSetter setSheetState) {
            return ListenableBuilder(
              listenable: controller,
              builder: (BuildContext _, Widget? __) {
                final bool isEs = controller.language == AppLanguage.es;
                final AppStrings strings = controller.strings;
                final List<String> allPresets = controller.allPresetNames;
                final List<String> filteredPresets = allPresets.where((String name) {
                  final bool isUser = controller.isUserPreset(name);
                  switch (selectedCategory) {
                    case PresetCategory.all:
                      return true;
                    case PresetCategory.saved:
                      return isUser;
                    default:
                      return !isUser &&
                          ExplorerController.categoryForPreset(name) ==
                              selectedCategory;
                  }
                }).toList(growable: false);

                String categoryLabel(PresetCategory cat) {
                  switch (cat) {
                    case PresetCategory.all:
                      return isEs ? 'Todas' : 'All';
                    case PresetCategory.popIndie:
                      return isEs ? 'Pop e Indie' : 'Pop & Indie';
                    case PresetCategory.jazzSoul:
                      return isEs ? 'Jazz y Soul' : 'Jazz & Soul';
                    case PresetCategory.modalGroove:
                      return isEs ? 'Modal y Groove' : 'Modal & Groove';
                    case PresetCategory.darkCinematic:
                      return isEs ? 'Oscuro y Cine' : 'Dark & Cinematic';
                    case PresetCategory.saved:
                      return isEs ? 'Guardadas' : 'Saved';
                  }
                }

                return DraggableScrollableSheet(
                  expand: false,
                  initialChildSize: 0.72,
                  minChildSize: 0.45,
                  maxChildSize: 0.9,
                  builder:
                      (BuildContext _, ScrollController scrollController) {
                    return SafeArea(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(20, 16, 16, 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: <Widget>[
                                Text(
                                  isEs ? 'Progresiones' : 'Presets',
                                  style: const TextStyle(
                                    color: AppDarkTheme.textPrimary,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                OutlinedButton(
                                  onPressed: () {
                                    Navigator.of(sheetContext).pop();
                                    showSavePresetDialog(
                                      context: context,
                                      controller: controller,
                                    );
                                  },
                                  child: Text(strings.savePresetLabel),
                                ),
                              ],
                            ),
                          ),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                            child: Row(
                              children: PresetCategory.values
                                  .map((PresetCategory cat) {
                                final bool isSelected =
                                    selectedCategory == cat;
                                return Padding(
                                  padding: const EdgeInsets.only(right: 6),
                                  child: ChoiceChip(
                                    label: Text(
                                      categoryLabel(cat),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: isSelected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                    selected: isSelected,
                                    onSelected: (_) => setSheetState(
                                      () => selectedCategory = cat,
                                    ),
                                  ),
                                );
                              }).toList(growable: false),
                            ),
                          ),
                          const Divider(
                            height: 1,
                            color: AppDarkTheme.borderSubtle,
                          ),
                          Expanded(
                            child: filteredPresets.isEmpty
                                ? Center(
                                    child: Text(
                                      isEs
                                          ? 'Aún no tienes progresiones guardadas.'
                                          : 'No saved progressions yet.',
                                      style: const TextStyle(
                                        color: AppDarkTheme.textMuted,
                                        fontSize: 13,
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    controller: scrollController,
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      8,
                                      16,
                                      20,
                                    ),
                                    itemCount: filteredPresets.length,
                                    itemBuilder: (BuildContext _, int index) {
                                      final String name =
                                          filteredPresets[index];
                                      final bool isUser =
                                          controller.isUserPreset(name);
                                      final bool selected =
                                          controller.activePresetName == name;
                                      final String displayName = isUser
                                          ? '★ $name'
                                          : strings.presetDisplayName(name);
                                      final String subtitle = isUser
                                          ? (isEs
                                              ? 'Progresión personalizada'
                                              : 'Custom progression')
                                          : ExplorerController.presetSubtitle(
                                              name,
                                              isEs: isEs,
                                            );
                                      return ListTile(
                                        dense: true,
                                        selected: selected,
                                        selectedTileColor: AppDarkTheme
                                            .tonicColor
                                            .withValues(alpha: 0.12),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        title: Text(
                                          displayName,
                                          style: TextStyle(
                                            color: selected
                                                ? AppDarkTheme.tonicColor
                                                : AppDarkTheme.textPrimary,
                                            fontWeight: selected
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                        subtitle: Text(
                                          subtitle,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppDarkTheme.textMuted,
                                            fontSize: 11.5,
                                          ),
                                        ),
                                        trailing: isUser
                                            ? IconButton(
                                                icon: const Icon(
                                                  Icons.delete_outline_rounded,
                                                  size: 18,
                                                  color: AppDarkTheme.textMuted,
                                                ),
                                                onPressed: () => controller
                                                    .deleteUserPreset(name),
                                              )
                                            : null,
                                        onTap: () {
                                          controller
                                              .loadPresetProgression(name);
                                          Navigator.of(sheetContext).pop();
                                        },
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Future<void> _checkForUpdates(
    BuildContext context,
    AppStrings strings,
  ) async {
    final bool isEs = controller.language == AppLanguage.es;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        backgroundColor: AppDarkTheme.cardSurface,
        content: Row(
          children: <Widget>[
            const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2.2),
            ),
            const SizedBox(width: 16),
            Text(
              isEs ? 'Buscando actualizaciones...' : 'Checking for updates...',
              style: const TextStyle(color: AppDarkTheme.textPrimary),
            ),
          ],
        ),
      ),
    );

    UpdateCheckResult? result;
    Object? error;
    try {
      result = await UpdateCheckerService.checkForUpdates();
    } catch (e) {
      error = e;
    }

    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    if (error != null || result == null) {
      await showDialog<void>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          backgroundColor: AppDarkTheme.cardSurface,
          title: Text(
            isEs ? 'No se pudo comprobar' : 'Update check failed',
            style: const TextStyle(color: AppDarkTheme.textPrimary),
          ),
          content: Text(
            isEs
                ? 'No se pudo conectar con GitHub. Revisa tu conexión e inténtalo de nuevo.'
                : 'Could not reach GitHub. Check your internet connection and try again.',
            style: const TextStyle(color: AppDarkTheme.textSecondary),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(isEs ? 'Cerrar' : 'Close'),
            ),
          ],
        ),
      );
      return;
    }

    final UpdateCheckResult update = result;
    if (!update.hasUpdate) {
      await showDialog<void>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          backgroundColor: AppDarkTheme.cardSurface,
          title: Text(
            isEs ? 'Estás al día' : "You're up to date",
            style: const TextStyle(color: AppDarkTheme.textPrimary),
          ),
          content: Text(
            isEs
                ? 'Ya tienes la última versión (${update.latestTag}).'
                : 'You are on the latest version (${update.latestTag}).',
            style: const TextStyle(color: AppDarkTheme.textSecondary),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text(isEs ? 'Cerrar' : 'Close'),
            ),
          ],
        ),
      );
      return;
    }

    final ValueNotifier<double?> progressNotifier = ValueNotifier<double?>(null);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ValueListenableBuilder<double?>(
        valueListenable: progressNotifier,
        builder: (BuildContext _, double? progress, Widget? __) => AlertDialog(
          backgroundColor: AppDarkTheme.cardSurface,
          title: Text(
            isEs
                ? 'Actualizando a ${update.latestTag}...'
                : 'Updating to ${update.latestTag}...',
            style: const TextStyle(color: AppDarkTheme.textPrimary),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              LinearProgressIndicator(value: progress),
              const SizedBox(height: 10),
              Text(
                progress != null
                    ? '${(progress * 100).toStringAsFixed(0)}%'
                    : (isEs ? 'Descargando...' : 'Downloading...'),
                style: const TextStyle(
                  color: AppDarkTheme.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final bool installed = await UpdateCheckerService.downloadAndInstallUpdate(
      update.downloadUrl,
      onProgress: (double? p) => progressNotifier.value = p,
    );
    progressNotifier.dispose();

    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).pop();

    if (!installed) {
      await UpdateCheckerService.openDownloadUrl(update.downloadUrl);
    }
  }
}

class _BigContextButton extends StatelessWidget {
  const _BigContextButton({
    required this.caption,
    required this.value,
    required this.accent,
    required this.trailingIcon,
    required this.onTap,
  });

  final String caption;
  final String value;
  final Color accent;
  final IconData trailingIcon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: AppDarkTheme.cardSurface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppDarkTheme.borderSubtle),
        ),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppDarkTheme.textMuted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: accent,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              trailingIcon,
              size: 18,
              color: AppDarkTheme.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeSwitchPill extends StatelessWidget {
  const _ModeSwitchPill({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: selected ? accent.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color:
                selected ? accent.withValues(alpha: 0.55) : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? accent : AppDarkTheme.textSecondary,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
