import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:rail_one/core/di/injection.dart';
import 'package:rail_one/core/theme/app_theme.dart';
import 'package:rail_one/presentation/splash/splash_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await configureDependencies();
  runApp(const RailOneApp());
}

class RailOneApp extends StatefulWidget {
  const RailOneApp({super.key});

  @override
  State<RailOneApp> createState() => _RailOneAppState();
}

class _RailOneAppState extends State<RailOneApp> with WidgetsBindingObserver {
  bool _obscured = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final obscured = switch (state) {
      AppLifecycleState.resumed => false,
      AppLifecycleState.inactive ||
      AppLifecycleState.hidden ||
      AppLifecycleState.paused ||
      AppLifecycleState.detached => true,
    };
    if (obscured == _obscured) return;
    setState(() => _obscured = obscured);
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          MaterialApp(
            title: 'RailOne',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light,
            home: const SplashPage(),
          ),
          if (_obscured) const _RecentsPrivacyBlur(),
        ],
      ),
    );
  }
}

class _RecentsPrivacyBlur extends StatelessWidget {
  const _RecentsPrivacyBlur();

  @override
  Widget build(BuildContext context) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 28, sigmaY: 28),
      child: const ColoredBox(color: Color(0x66FFFFFF)),
    );
  }
}
