// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../state/explorer_controller.dart';

/// Wraps an interactive control with a lightweight native tooltip without
/// mutating controller state or triggering workspace rebuilds on hover.
class ExplainedControl extends StatelessWidget {
  const ExplainedControl({
    super.key,
    required this.controller,
    required this.explanation,
    required this.child,
  });

  final ExplorerController controller;
  final String explanation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: explanation,
      waitDuration: const Duration(milliseconds: 350),
      child: child,
    );
  }
}
