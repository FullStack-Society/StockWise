import 'package:material_ui/material_ui.dart';

import '../core/preferences/app_preferences.dart';
import '../core/theme/app_theme.dart';
import 'auth_gate.dart';

class StockWiseApp extends StatefulWidget {
  const StockWiseApp({super.key});

  @override
  State<StockWiseApp> createState() => _StockWiseAppState();
}

class _StockWiseAppState extends State<StockWiseApp> {
  final _preferences = AppPreferences();

  @override
  void dispose() {
    _preferences.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _preferences,
    builder: (context, _) {
      final density = _preferences.density == 'compact'
          ? VisualDensity.compact
          : VisualDensity.standard;
      return MaterialApp(
        title: 'StockWise',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light.copyWith(visualDensity: density),
        darkTheme: AppTheme.dark.copyWith(visualDensity: density),
        themeMode: switch (_preferences.theme) {
          'light' => ThemeMode.light,
          'system' => ThemeMode.system,
          _ => ThemeMode.dark,
        },
        home: AppPreferencesScope(
          preferences: _preferences,
          child: const AuthGate(),
        ),
      );
    },
  );
}
