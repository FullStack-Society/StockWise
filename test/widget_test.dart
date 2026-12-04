import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockwise_mobile/core/network/api_client.dart';
import 'package:stockwise_mobile/core/network/session_store.dart';
import 'package:stockwise_mobile/features/auth/auth_service.dart';
import 'package:stockwise_mobile/features/auth/auth_entry_screen.dart';
import 'package:stockwise_mobile/features/auth/login_screen.dart';

void main() {
  testWidgets('Login screen is available before a mobile session exists', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authService: AuthService(ApiClient(), const SessionStore()),
          onSignedIn: (_) async {},
        ),
      ),
    );
    expect(find.text('sign in to your StockWise account.'), findsOneWidget);
    expect(find.text('email@gmail.com'), findsOneWidget);
    expect(find.text('Sign in'), findsNWidgets(2));
  });

  testWidgets('Login password can be shown and hidden', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authService: AuthService(ApiClient(), const SessionStore()),
          onSignedIn: (_) async {},
        ),
      ),
    );

    expect(
      tester
          .widgetList<EditableText>(find.byType(EditableText))
          .elementAt(1)
          .obscureText,
      isTrue,
    );
    await tester.tap(find.byTooltip('Show password'));
    await tester.pump();
    expect(
      tester
          .widgetList<EditableText>(find.byType(EditableText))
          .elementAt(1)
          .obscureText,
      isFalse,
    );
    await tester.tap(find.byTooltip('Hide password'));
    await tester.pump();
    expect(
      tester
          .widgetList<EditableText>(find.byType(EditableText))
          .elementAt(1)
          .obscureText,
      isTrue,
    );
  });

  testWidgets('Registration password fields can be shown independently', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: CreateAccountScreen(
          authService: AuthService(ApiClient(), const SessionStore()),
          onSignedIn: (_) async {},
        ),
      ),
    );

    final passwordFields = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .toList()
        .sublist(3, 5);
    expect(
      passwordFields.map((field) => field.obscureText),
      everyElement(isTrue),
    );

    await tester.tap(find.byTooltip('Show password').first);
    await tester.pump();
    final fieldsAfterFirstToggle = tester
        .widgetList<EditableText>(find.byType(EditableText))
        .toList()
        .sublist(3, 5);
    expect(fieldsAfterFirstToggle[0].obscureText, isFalse);
    expect(fieldsAfterFirstToggle[1].obscureText, isTrue);
  });
}
