import 'package:material_ui/material_ui.dart';

import '../core/theme/app_theme.dart';
import 'auth_gate.dart';

class StockWiseApp extends StatelessWidget {
  const StockWiseApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'StockWise',
    debugShowCheckedModeBanner: false,
    theme: AppTheme.dark,
    home: const AuthGate(),
  );
}
