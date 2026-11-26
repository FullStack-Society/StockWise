import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockwise_mobile/core/network/api_client.dart';
import 'package:stockwise_mobile/core/network/session_store.dart';
import 'package:stockwise_mobile/features/auth/auth_service.dart';
import 'package:stockwise_mobile/features/auth/sign_in_screen.dart';

void main() {
  testWidgets('Sign-in screen is available before a mobile session exists', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SignInScreen(
          authService: AuthService(ApiClient(), const SessionStore()),
          onSignedIn: (_) async {},
        ),
      ),
    );
    expect(find.text('Welcome back'), findsOneWidget);
    expect(find.text('Gmail address'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });
}
