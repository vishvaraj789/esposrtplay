import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../routes/route_names.dart';
import '../../auth/provider/auth_provider.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _redirect();
  }

  Future<void> _redirect() async {
    // Keep the splash on screen for a minimum, visible duration...
    final minDelay = Future.delayed(const Duration(seconds: 2));

    // ...while resolving auth state in parallel, with a timeout so a
    // slow/broken network can't leave the user stuck here forever.
    User? user;
    try {
      user = await ref
          .read(authStateProvider.future)
          .timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('[splash] auth check failed: $e');
      user = null; // fail safe -> send to login rather than hang
    }

    await minDelay;
    if (!mounted) return;

    context.go(user != null ? Routes.home : Routes.login);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Same colour as the native launch screen, so there is no flash.
      backgroundColor: const Color(0xFF0D0B12),
      body: Stack(
        children: [
          Center(
            child: Image.asset(
              'assets/images/esportplay_logo.png',
              width: 220,
              semanticLabel: 'EsportPlay',
            ),
          ),
          const Align(
            alignment: Alignment(0, 0.72),
            child: SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 3, color: Color(0xFF9B2CFF)),
            ),
          ),
        ],
      ),
    );
  }
}