import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../providers/splash_providers.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  static const routePath = '/splash';
  static const routeName = 'splash';

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  Future<void> _startTimer() async {
    // 0.8 seconds delay for splash screen
    await Future.delayed(const Duration(milliseconds: 800));
    if (mounted) {
      ref.read(splashFinishedProvider.notifier).finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Background color #ffe184 as requested
    return Scaffold(
      backgroundColor: const Color(0xFFFFE184),
      body: Center(
        child: Image.asset(
          'assets/images/yepster_early.png',
          width: 220,
          errorBuilder: (context, error, stackTrace) {
            // Fallback if image is missing
            return Text(
              AppConstants.appName,
              style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF505050),
                  ),
            );
          },
        ),
      ),
    );
  }
}
