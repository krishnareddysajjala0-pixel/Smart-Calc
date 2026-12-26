import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'models/app_settings.dart';
import 'state/app_controller.dart';
import 'ui/home_screen.dart';
import 'ui/screens/passcode_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const KrishCalcApp());
}

class KrishCalcApp extends StatefulWidget {
  const KrishCalcApp({super.key});

  @override
  State<KrishCalcApp> createState() => _KrishCalcAppState();
}

class _KrishCalcAppState extends State<KrishCalcApp> {
  final AppController _controller = AppController();

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onState);
    _controller.init().then((_) {
      if (_controller.settings.fullScreenMode) {
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
      }
    });
  }

  @override
  void dispose() {
    _controller.removeListener(_onState);
    _controller.dispose();
    super.dispose();
  }

  void _onState() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = _controller.settings;
    final mode = switch (s.appThemeMode) {
      AppThemeMode.light => ThemeMode.light,
      AppThemeMode.dark => ThemeMode.dark,
      AppThemeMode.system => ThemeMode.system,
    };

    return MaterialApp(
      title: 'Smart Calc',
      debugShowCheckedModeBanner: false,
      themeMode: mode,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: s.lightTheme.readableAccent,
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: s.darkTheme.readableAccent,
        brightness: Brightness.dark,
      ),
      home: !_controller.isLoaded
          ? const Scaffold(
              backgroundColor: Color(0xFF0E1428),
              body: Center(
                child: SizedBox(
                  width: 32,
                  height: 32,
                  child: CircularProgressIndicator(
                    color: Color(0xFFFF9F0A),
                    strokeWidth: 3,
                  ),
                ),
              ),
            )
          : (_controller.isLocked
              ? PasscodeScreen(controller: _controller)
              : HomeScreen(controller: _controller)),
    );
  }
}
