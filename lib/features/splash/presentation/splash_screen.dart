import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_strings.dart';

/// Shown on every app start, for a short moment, before the first real
/// screen. Then it opens [next].
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.next});

  /// Route name to open after the splash, e.g. Welcome or My Family.
  final String next;

  static const Duration holdFor = Duration(milliseconds: 2200);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future<void>.delayed(SplashScreen.holdFor, () {
      if (!mounted) return;
      Navigator.of(context).pushReplacementNamed(widget.next);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      body: Center(
        child: Image.asset(
          'assets/icon/logo_art.png',
          width: 180,
          semanticLabel: AppStrings.appName,
        ),
      ),
    );
  }
}
