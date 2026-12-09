import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockwise_mobile/features/settings/settings_page.dart';

void main() {
  testWidgets(
    'Security & Privacy tab scrolls to the section after settings load',
    (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final settings = Completer<List<Map<String, dynamic>>>();
      final controllers = [
        for (var index = 0; index < 5; index++) TextEditingController(),
      ];
      addTearDown(() {
        for (final controller in controllers) {
          controller.dispose();
        }
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SettingsPage(
              settings: settings.future,
              avatarData: null,
              uploadingAvatar: false,
              nameController: controllers[0],
              reorderPointController: controllers[1],
              currentPasswordController: controllers[2],
              newPasswordController: controllers[3],
              confirmPasswordController: controllers[4],
              timezone: 'Asia/Manila',
              theme: 'dark',
              currency: 'PHP',
              dateFormat: 'mdy',
              density: 'comfortable',
              invitationNotifications: true,
              stockAlertsEnabled: true,
              prioritizeLowStock: false,
              autoSync: false,
              loginAlerts: false,
              autoSignOut: false,
              analyticsConsent: false,
              mfaEnabled: false,
              saving: false,
              onRetry: () {},
              onTimezoneChanged: (_) {},
              onThemeChanged: (_) {},
              onCurrencyChanged: (_) {},
              onDateFormatChanged: (_) {},
              onDensityChanged: (_) {},
              onInvitationNotificationsChanged: (_) {},
              onStockAlertsChanged: (_) {},
              onPrioritizeLowStockChanged: (_) {},
              onAutoSyncChanged: (_) {},
              onLoginAlertsChanged: (_) {},
              onAutoSignOutChanged: (_) {},
              onAnalyticsConsentChanged: (_) {},
              onSave: () {},
              onChooseAvatar: () {},
              onRemoveAvatar: () {},
              onChangePassword: () {},
              onStartMfa: () {},
              onDisableMfa: () {},
              onDeleteAccount: () {},
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.text('Security & Privacy'));
      await tester.pump();
      settings.complete([
        {'email': 'owner@example.com'},
      ]);
      await tester.pumpAndSettle();

      final securityHeading = find.text('Security & privacy');
      expect(securityHeading, findsOneWidget);
      expect(tester.getTopLeft(securityHeading).dy, lessThan(300));
      expect(find.text('Login alert emails'), findsOneWidget);
    },
  );
}
