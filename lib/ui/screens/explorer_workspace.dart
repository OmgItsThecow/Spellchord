import 'package:flutter/foundation.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../state/explorer_controller.dart';
import '../theme/dark_theme.dart';
import '../visualizers/visualizer_container.dart';
import '../widgets/explained_control.dart';
import '../widgets/improv_scales_panel.dart';
import '../widgets/key_center_bar.dart';
import '../widgets/modal_interchange_panel.dart';
import '../widgets/progression_timeline.dart';
import '../widgets/voice_leading_panel.dart';

/// Main responsive workspace uniting Key Center controls, Progression Timeline,
/// Borrowed Swaps & Improv Scales (plus optional Theory Inspector), and
/// interactive Piano/Guitar visualizers.
class ExplorerWorkspace extends StatefulWidget {
  const ExplorerWorkspace({
    super.key,
    required this.controller,
  });

  final ExplorerController controller;

  @override
  State<ExplorerWorkspace> createState() => _ExplorerWorkspaceState();
}

class _ExplorerWorkspaceState extends State<ExplorerWorkspace> {
  // 0 = Borrowed Swaps, 1 = Improv Scales, 2 = Theory Inspector (when enabled)
  int _narrowPanelTab = 0;

  bool get _isDesktop =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.windows ||
          defaultTargetPlatform == TargetPlatform.linux ||
          defaultTargetPlatform == TargetPlatform.macOS);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (BuildContext context, _) {
        final Widget workspace = _buildMainWorkspace();
        final Widget root = _isDesktop
            ? CallbackShortcuts(
                bindings: <ShortcutActivator, VoidCallback>{
                  const SingleActivator(
                    LogicalKeyboardKey.keyZ,
                    control: true,
                  ): () => widget.controller.undo(),
                  const SingleActivator(
                    LogicalKeyboardKey.keyZ,
                    meta: true,
                  ): () => widget.controller.undo(),
                  const SingleActivator(
                    LogicalKeyboardKey.keyY,
                    control: true,
                  ): () => widget.controller.redo(),
                  const SingleActivator(
                    LogicalKeyboardKey.keyZ,
                    control: true,
                    shift: true,
                  ): () => widget.controller.redo(),
                  const SingleActivator(
                    LogicalKeyboardKey.keyZ,
                    meta: true,
                    shift: true,
                  ): () => widget.controller.redo(),
                },
                child: Focus(
                  autofocus: true,
                  child: workspace,
                ),
              )
            : workspace;

        return ColoredBox(
          color: AppDarkTheme.bgPrimary,
          child: root,
        );
      },
    );
  }

  Widget _buildMainWorkspace() {
    return Scaffold(
      backgroundColor: AppDarkTheme.bgPrimary,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final bool isWide = constraints.maxWidth >= 860;
            final bool useScrollableLayout =
                !isWide || constraints.maxHeight < 820;

            if (useScrollableLayout) {
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    KeyCenterBar(controller: widget.controller),
                    ProgressionTimeline(controller: widget.controller),
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: SizedBox(
                        height: widget.controller.visualizerMode ==
                                VisualizerMode.piano
                            ? 320
                            : 470,
                        child: VisualizerContainer(
                          controller: widget.controller,
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 360,
                      child: _buildCreativeSplit(isWide),
                    ),
                  ],
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                KeyCenterBar(controller: widget.controller),
                ProgressionTimeline(controller: widget.controller),
                Expanded(
                  flex: 5,
                  child: _buildCreativeSplit(isWide),
                ),
                Expanded(
                  flex: 5,
                  child: VisualizerContainer(controller: widget.controller),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildCreativeSplit(bool isWide) {
    final bool showTheory = widget.controller.showTheoryInspector;
    final int safeNarrowTab =
        (!showTheory && _narrowPanelTab > 1) ? 0 : _narrowPanelTab;

    if (isWide) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              flex: 5,
              child: ModalInterchangePanel(controller: widget.controller),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 5,
              child: ImprovScalesPanel(controller: widget.controller),
            ),
            if (showTheory) ...<Widget>[
              const SizedBox(width: 12),
              Expanded(
                flex: 5,
                child: VoiceLeadingPanel(controller: widget.controller),
              ),
            ],
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: ExplainedControl(
                  controller: widget.controller,
                  explanation: widget.controller.strings.modalInterchangeTabTip,
                  child: _TabPill(
                    label: widget.controller.strings.modalInterchangeTab,
                    selected: safeNarrowTab == 0,
                    accent: AppDarkTheme.borrowedColor,
                    onTap: () => setState(() => _narrowPanelTab = 0),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ExplainedControl(
                  controller: widget.controller,
                  explanation: widget.controller.strings.improvScalesTabTip,
                  child: _TabPill(
                    label: widget.controller.strings.improvScalesTab,
                    selected: safeNarrowTab == 1,
                    accent: AppDarkTheme.subdominantColor,
                    onTap: () => setState(() => _narrowPanelTab = 1),
                  ),
                ),
              ),
              if (showTheory) ...<Widget>[
                const SizedBox(width: 8),
                Expanded(
                  child: ExplainedControl(
                    controller: widget.controller,
                    explanation: widget.controller.strings.voiceLeadingTabTip,
                    child: _TabPill(
                      label: widget.controller.strings.voiceLeadingTab,
                      selected: safeNarrowTab == 2,
                      accent: AppDarkTheme.accentFor(
                        isPiano: widget.controller.visualizerMode ==
                            VisualizerMode.piano,
                      ),
                      onTap: () => setState(() => _narrowPanelTab = 2),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: switch (safeNarrowTab) {
              0 => ModalInterchangePanel(controller: widget.controller),
              1 => ImprovScalesPanel(controller: widget.controller),
              _ => VoiceLeadingPanel(controller: widget.controller),
            },
          ),
        ],
      ),
    );
  }
}

class _TabPill extends StatelessWidget {
  const _TabPill({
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
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? accent.withValues(alpha: 0.16)
              : AppDarkTheme.cardSurface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? accent : AppDarkTheme.borderSubtle,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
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
