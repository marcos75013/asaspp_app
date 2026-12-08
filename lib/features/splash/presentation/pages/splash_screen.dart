import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/pulse_theme.dart';
import '../../../../core/storage/auth_storage.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();

    _restoreSession();
  }

  Future<void> _restoreSession() async {
    final storage = AuthStorage();
    final session = await storage.getSession();
    final associationId = await storage.getActiveAssociationId();
    if (!mounted) return;
    context.go(
      session.token != null && associationId != null ? '/home' : '/login',
    );
  }

  @override
  Widget build(BuildContext context) => const StartupView();
}

class StartupView extends StatefulWidget {
  const StartupView({super.key, this.onRetry});

  final VoidCallback? onRetry;

  @override
  State<StartupView> createState() => _StartupViewState();
}

class _StartupViewState extends State<StartupView> {
  late final Timer _slowLoad;
  bool _showStatus = false;

  @override
  void initState() {
    super.initState();
    _slowLoad = Timer(const Duration(milliseconds: 600), () {
      setState(() => _showStatus = true);
    });
  }

  @override
  void dispose() {
    _slowLoad.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = PulseTheme.build(Theme.of(context).brightness);
    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: Center(
        child: widget.onRetry != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Impossible de charger ton association.'),
                  TextButton(
                    onPressed: widget.onRetry,
                    child: const Text('Réessayer'),
                  ),
                ],
              )
            : _showStatus
            ? Semantics(liveRegion: true, child: const Text('Chargement…'))
            : null,
      ),
    );
  }
}
