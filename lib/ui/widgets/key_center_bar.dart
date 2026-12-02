// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/audio/chord_synthesizer.dart';
import '../../core/localization/app_strings.dart';
import '../../core/models/midi_pitch.dart';
import '../../core/models/scale_mode.dart';
import '../../state/explorer_controller.dart';
import '../theme/dark_theme.dart';
import 'explained_control.dart';
import 'save_preset_dialog.dart';
import '../../services/update_checker_service.dart';

/// Top control bar displaying tonal center detection/locking, preset selector,
/// Basic/Advanced complexity toggle, language toggle, and global voice-leading reset.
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

    final ScaleMode dropdownMode = isBasic
        ? (activeMode.isMinorFamily ? ScaleMode.aeolian : ScaleMode.ionian)
        : activeMode;

    final List<ScaleMode> availableModes = isBasic
        ? const <ScaleMode>[ScaleMode.ionian, ScaleMode.aeolian]
        : ScaleMode.values;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: const BoxDecoration(
        color: AppDarkTheme.bgWorkspace,
        border: Border(
          bottom: BorderSide(color: AppDarkTheme.borderSubtle),
        ),
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: <Widget>[
          // Brand & subtitle
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Image.asset(
                'assets/icon/app_icon.png',
                width: 42,
                height: 42,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  strings.appTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppDarkTheme.textPrimary,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.4,
                  ),
                ),
              ),
            ],
          ),

          // Controls cluster: Mode Toggle, Language Toggle, Key Center, Presets, Optimal
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              // Basic vs Advanced Mode segmented toggle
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
                        accent: AppDarkTheme.accentFor(
                          isPiano:
                              controller.visualizerMode == VisualizerMode.piano,
                        ),
                        onTap: () =>
                            controller.setComplexityMode(ComplexityMode.basic),
                      ),
                    ),
                    const SizedBox(width: 3),
                    ExplainedControl(
                      controller: controller,
                      explanation: strings.switchToAdvancedTip,
                      child: _ModeSwitchPill(
                        label: strings.advancedModeLabel,
                        selected: !isBasic,
                        accent: controller.visualizerMode ==
                                VisualizerMode.piano
                            ? AppDarkTheme.tonicColor
                            : AppDarkTheme.pelicanPink,
                        onTap: () => controller
                            .setComplexityMode(ComplexityMode.advanced),
                      ),
                    ),
                  ],
                ),
              ),

              // Quick Language Switcher (EN / ES)
              ExplainedControl(
                controller: controller,
                explanation: strings.toggleLanguageTip,
                child: InkWell(
                  onTap: controller.toggleLanguage,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 6.5),
                    decoration: BoxDecoration(
                      color: AppDarkTheme.cardSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppDarkTheme.borderSubtle),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          Icons.translate_rounded,
                          size: 14,
                          color: AppDarkTheme.textSecondary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          controller.language == AppLanguage.en ? 'EN' : 'ES',
                          style: const TextStyle(
                            color: AppDarkTheme.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Check for updates button
              ExplainedControl(
                controller: controller,
                explanation: controller.language == AppLanguage.es
                    ? 'Buscar actualizaciones disponibles en GitHub.'
                    : 'Check for available updates on GitHub.',
                child: InkWell(
                  onTap: () => _checkForUpdates(context, strings),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(6.5),
                    decoration: BoxDecoration(
                      color: AppDarkTheme.cardSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppDarkTheme.borderSubtle),
                    ),
                    child: const Icon(
                      Icons.system_update_alt_rounded,
                      size: 16,
                      color: AppDarkTheme.textSecondary,
                    ),
                  ),
                ),
              ),

              // Compact Settings sheet button
              ExplainedControl(
                controller: controller,
                explanation: controller.language == AppLanguage.es
                    ? 'Abrir ajustes de tempo, bucle y visualización.'
                    : 'Open tempo, loop, and display settings.',
                child: InkWell(
                  onTap: () => _openMixAccompanimentSheet(context),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding: const EdgeInsets.all(6.5),
                    decoration: BoxDecoration(
                      color: AppDarkTheme.cardSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppDarkTheme.borderSubtle),
                    ),
                    child: const Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: AppDarkTheme.textSecondary,
                    ),
                  ),
                ),
              ),

              // Audio mute/unmute toggle
              ExplainedControl(
                controller: controller,
                explanation: strings.soundToggleTip(controller.soundEnabled),
                child: InkWell(
                  onTap: controller.toggleSound,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 6.5),
                    decoration: BoxDecoration(
                      color: controller.soundEnabled
                          ? AppDarkTheme.accentFor(
                              isPiano: controller.visualizerMode ==
                                  VisualizerMode.piano,
                            ).withValues(alpha: 0.14)
                          : AppDarkTheme.cardSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: controller.soundEnabled
                            ? AppDarkTheme.accentFor(
                                isPiano: controller.visualizerMode ==
                                    VisualizerMode.piano,
                              ).withValues(alpha: 0.45)
                            : AppDarkTheme.borderSubtle,
                      ),
                    ),
                    child: Icon(
                      controller.soundEnabled
                          ? Icons.volume_up_rounded
                          : Icons.volume_off_rounded,
                      size: 15,
                      color: controller.soundEnabled
                          ? AppDarkTheme.accentFor(
                              isPiano: controller.visualizerMode ==
                                  VisualizerMode.piano,
                            )
                          : AppDarkTheme.textMuted,
                    ),
                  ),
                ),
              ),

              // Key center detection & locking controls
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppDarkTheme.cardSurface,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: isLocked
                        ? AppDarkTheme.subdominantColor.withValues(alpha: 0.55)
                        : AppDarkTheme.borderSubtle,
                  ),
                ),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      isBasic
                          ? strings.keyBasicLabel
                          : (isLocked ? strings.keyLocked : strings.keyAuto),
                      style: TextStyle(
                        color: isLocked
                            ? AppDarkTheme.subdominantColor
                            : AppDarkTheme.accentFor(
                                isPiano: controller.visualizerMode ==
                                    VisualizerMode.piano,
                              ),
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                    ExplainedControl(
                      controller: controller,
                      explanation: strings.keyRootTip,
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          value: activeTonic,
                          isDense: true,
                          dropdownColor: AppDarkTheme.cardElevated,
                          style: const TextStyle(
                            color: AppDarkTheme.textPrimary,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                          items: List<DropdownMenuItem<int>>.generate(
                            12,
                            (int pc) => DropdownMenuItem<int>(
                              value: pc,
                              child: Text(
                                MidiPitch.pitchClassName(
                                  pc,
                                  preferFlat: preferFlat,
                                ),
                              ),
                            ),
                          ),
                          onChanged: (int? val) {
                            if (val != null) {
                              controller.setLockedKey(val, dropdownMode);
                            }
                          },
                        ),
                      ),
                    ),
                    ExplainedControl(
                      controller: controller,
                      explanation: strings.keyScaleTip,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 185),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<ScaleMode>(
                            value: dropdownMode,
                            isDense: true,
                            isExpanded: true,
                            dropdownColor: AppDarkTheme.cardElevated,
                            style: const TextStyle(
                              color: AppDarkTheme.textSecondary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                            ),
                            items: availableModes
                                .map(
                                  (ScaleMode mode) =>
                                      DropdownMenuItem<ScaleMode>(
                                    value: mode,
                                    child: Text(
                                      isBasic
                                          ? strings.basicScaleLabel(mode)
                                          : mode.label,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (ScaleMode? mode) {
                              if (mode != null) {
                                controller.setLockedKey(activeTonic, mode);
                              }
                            },
                          ),
                        ),
                      ),
                    ),
                    if (!isBasic)
                      ExplainedControl(
                        controller: controller,
                        explanation: strings.keyLockTip(isLocked),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(6),
                          onTap: controller.toggleKeyLock,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              isLocked
                                  ? Icons.lock_rounded
                                  : Icons.lock_open_rounded,
                              size: 16,
                              color: isLocked
                                  ? AppDarkTheme.subdominantColor
                                  : AppDarkTheme.textSecondary,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Progression preset switcher
              ExplainedControl(
                controller: controller,
                explanation: strings.presetTip,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppDarkTheme.cardSurface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: AppDarkTheme.borderSubtle),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        strings.presetLabel,
                        style: const TextStyle(
                          color: AppDarkTheme.textMuted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.7,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 230),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              hint: Text(
                                strings.loadProgressionHint,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: AppDarkTheme.textPrimary,
                                  fontSize: 12.5,
                                ),
                              ),
                              isDense: true,
                              dropdownColor: AppDarkTheme.cardElevated,
                              style: const TextStyle(
                                color: AppDarkTheme.textPrimary,
                                fontSize: 12.5,
                              ),
                              items: controller.allPresetNames
                                  .map(
                                    (String name) => DropdownMenuItem<String>(
                                      value: name,
                                      child: Text(
                                        controller.isUserPreset(name)
                                            ? '★ $name'
                                            : strings.presetDisplayName(name),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              value: (controller.activePresetName != null &&
                                      controller.allPresetNames.contains(
                                          controller.activePresetName))
                                  ? controller.activePresetName
                                  : null,
                              onChanged: (String? name) {
                                if (name != null) {
                                  controller.loadPresetProgression(name);
                                }
                              },
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // Save / manage custom user presets button
              ExplainedControl(
                controller: controller,
                explanation: strings.savePresetTip,
                child: InkWell(
                  onTap: () => showSavePresetDialog(
                    context: context,
                    controller: controller,
                  ),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: AppDarkTheme.cardSurface,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppDarkTheme.subdominantColor
                            .withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Icon(
                          Icons.bookmark_add_outlined,
                          size: 14,
                          color: AppDarkTheme.subdominantColor,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          strings.savePresetLabel,
                          style: const TextStyle(
                            color: AppDarkTheme.subdominantColor,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // Global total movement + reset button (Advanced Mode)
              if (!isBasic)
                ExplainedControl(
                  controller: controller,
                  explanation: strings.optimalVlTip(isBasic: isBasic),
                  child: InkWell(
                    onTap: controller.resetAllInversionsToOptimal,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: AppDarkTheme.accentFor(
                          isPiano:
                              controller.visualizerMode == VisualizerMode.piano,
                        ).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: AppDarkTheme.accentFor(
                            isPiano: controller.visualizerMode ==
                                VisualizerMode.piano,
                          ).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.auto_fix_high_rounded,
                            size: 14,
                            color: AppDarkTheme.accentFor(
                              isPiano: controller.visualizerMode ==
                                  VisualizerMode.piano,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            strings.optimalVlLabel(
                              controller.totalProgressionSemitoneCost,
                              isBasic: isBasic,
                            ),
                            style: TextStyle(
                              color: AppDarkTheme.accentFor(
                                isPiano: controller.visualizerMode ==
                                    VisualizerMode.piano,
                              ),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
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

  void _openMixAccompanimentSheet(BuildContext context) {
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
                          isEs ? 'Ajustes' : 'Settings',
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
                            ArpeggioPattern.upUp =>
                              isEs ? 'Sube-Sube' : 'Up-Up',
                            ArpeggioPattern.downDown =>
                              isEs ? 'Baja-Baja' : 'Down-Down',
                            ArpeggioPattern.random =>
                              isEs ? 'Aleatorio' : 'Random',
                          },
                        ),
                      ),
                    ),
                    if (controller.visualizerMode == VisualizerMode.guitar)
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
                  ],
                ),
              ),
            );
          },
        );
      },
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
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4.5),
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
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
