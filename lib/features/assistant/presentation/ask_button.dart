import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/routes/app_routes.dart';

/// Floating "Ask" button that opens the document chat. Shown by MainShell
/// on every tab.
class AskButton extends StatelessWidget {
  const AskButton({super.key});

  @override
  Widget build(BuildContext context) => FloatingActionButton.extended(
    heroTag: 'ask',
    tooltip: 'Ask about your documents',
    onPressed: () => Navigator.pushNamed(context, AppRoutes.assistant),
    backgroundColor: AppColors.primary,
    foregroundColor: AppColors.white,
    icon: const Icon(Icons.chat_bubble_outline_rounded),
    label: const Text('Ask'),
  );
}
