import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockwise_mobile/core/network/api_client.dart';
import 'package:stockwise_mobile/core/network/session_store.dart';
import 'package:stockwise_mobile/core/preferences/app_preferences.dart';
import 'package:stockwise_mobile/features/auth/auth_service.dart';
import 'package:stockwise_mobile/features/auth/auth_entry_screen.dart';
import 'package:stockwise_mobile/features/auth/forgot_password_screen.dart';
import 'package:stockwise_mobile/features/auth/login_screen.dart';
import 'package:stockwise_mobile/features/inventory/inventory_page.dart';
import 'package:stockwise_mobile/features/orders/orders_page.dart';
import 'package:stockwise_mobile/features/users/users_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _TestSessionStore extends SessionStore {
  @override
  Future<String> getOrCreateDeviceId() async => 'test-device-id';
}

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
    expect(find.text('New to StockWise?\nCreate an account'), findsOneWidget);
  });

  testWidgets('Remember me is selectable and sent with mobile sign-in', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Map<String, dynamic>? requestBody;
    AuthResult? signedIn;
    final client = MockClient((request) async {
      requestBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response(
        jsonEncode({
          'access_token': 'test-token',
          'user': {'email': 'user@example.com', 'name': 'Test User'},
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });
    addTearDown(client.close);

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          authService: AuthService(
            ApiClient(client: client),
            _TestSessionStore(),
          ),
          onSignedIn: (result) async {
            signedIn = result;
          },
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.enterText(
      find.byType(TextFormField).at(0),
      'user@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'password');
    await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(requestBody?['remember_me'], isTrue);
    expect(signedIn?.rememberMe, isTrue);
  });

  testWidgets('Create order is on the right of the date filter row', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: OrdersPage(
          orders: Future.value(<Map<String, dynamic>>[]),
          onRefresh: () async {},
          onCreate: () {},
          onHistory: () {},
          onEdit: (_) {},
          onReceive: (_, _) {},
          onDelete: (_) {},
        ),
      ),
    );
    await tester.pump();

    final filterRect = tester.getRect(find.text('Filter dates'));
    final createRect = tester.getRect(find.text('Create order'));
    expect(createRect.center.dy, closeTo(filterRect.center.dy, 1));
    expect(createRect.left, greaterThan(filterRect.right));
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

  testWidgets('Password reset accepts the emailed reset link', (tester) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var submitted = false;
    final client = MockClient((request) async {
      submitted = request.url.path == '/api/auth/reset-password';
      return http.Response('', 204);
    });
    await tester.pumpWidget(
      MaterialApp(
        home: ForgotPasswordScreen(
          authService: AuthService(
            ApiClient(client: client),
            const SessionStore(),
          ),
        ),
      ),
    );

    await tester.tap(find.text('I already have a reset link'));
    await tester.pumpAndSettle();
    final resetFields = find.byType(TextField);
    await tester.enterText(
      resetFields.at(0),
      'https://stockwise.example/reset-password?token=${'t' * 40}',
    );
    await tester.enterText(resetFields.at(1), 'StrongPass!123');
    await tester.enterText(resetFields.at(2), 'StrongPass!123');
    await tester.tap(find.widgetWithText(FilledButton, 'Set new password'));
    await tester.pumpAndSettle();

    expect(submitted, isTrue);
    expect(
      find.text('Your password has been updated. You can sign in now.'),
      findsOneWidget,
    );
    client.close();
  });

  testWidgets('Users page filters members and paginates results', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final members = List.generate(
      12,
      (index) => <String, dynamic>{
        'full_name': 'Member ${index + 1}',
        'email': 'member${index + 1}@example.com',
        'role': index.isEven ? 'staff' : 'manager',
        'status': 'Active',
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UsersPage(
            members: Future.value(members),
            role: 'owner',
            email: 'owner@example.com',
            canInvite: true,
            onRefresh: () async {},
            onRenameOrganization: () {},
            onTransferOwnership: () {},
            onDeleteOrganization: () {},
            onInvite: () {},
            onLeave: () {},
            onChangeRole: (_, _) {},
            canRemove: (_) => false,
            onRemove: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Showing 1-10 of 12 users'), findsOneWidget);
    final nextPage = find.byTooltip('Next page');
    await tester.ensureVisible(nextPage);
    await tester.tap(nextPage);
    await tester.pumpAndSettle();
    expect(find.text('Showing 11-12 of 12 users'), findsOneWidget);
    expect(find.text('Member 11'), findsOneWidget);

    final search = find.byType(TextField);
    await tester.ensureVisible(search);
    await tester.enterText(search, 'member 12');
    await tester.pumpAndSettle();
    expect(find.text('Showing 1-1 of 1 users'), findsOneWidget);
    expect(find.text('Member 12'), findsOneWidget);
    expect(find.text('Member 1'), findsNothing);
  });

  testWidgets('Inventory page selection is bulk-scoped and paginated', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final products = List.generate(
      12,
      (index) => <String, dynamic>{
        'product_id': index + 1,
        'product_name': 'Product ${index + 1}',
        'sku': 'SKU-${index + 1}',
        'price': 2,
        'quantity': 20,
        'reorder_point': 5,
      },
    );
    final productsFuture = Future.value(products);
    final categoriesFuture = Future<List<Map<String, dynamic>>>.value(const []);
    final selected = <int>{};
    final searchController = TextEditingController();
    addTearDown(searchController.dispose);
    var page = 1;
    await tester.pumpWidget(
      AppPreferencesScope(
        preferences: AppPreferences(),
        child: MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, update) => InventoryPage(
                items: productsFuture,
                categories: categoriesFuture,
                searchController: searchController,
                status: null,
                categoryId: null,
                onRefresh: () async {},
                onSearch: () {},
                onStatusChanged: (_) {},
                onCategoryChanged: (_) {},
                onManageCategories: () {},
                onShowMovements: () {},
                onExportCsv: () {},
                onImportCsv: () {},
                onAddProduct: () {},
                onStocktake: (_) {},
                onEdit: (_) {},
                onAdjust: (_) {},
                onDelete: (_) {},
                onDeleteSelected: () {},
                onTogglePageSelection: (ids) =>
                    update(() => selected.addAll(ids)),
                onToggleProductSelection: (id) => update(() {
                  if (!selected.add(id)) selected.remove(id);
                }),
                page: page,
                selectedProductIds: selected,
                onPageChanged: (value) => update(() => page = value),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, 'Select page'));
    await tester.pumpAndSettle();
    expect(find.text('Delete selected (10)'), findsOneWidget);

    final nextPage = find.byTooltip('Next page');
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(nextPage, 250, scrollable: scrollable);
    await tester.tap(nextPage);
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Product 11'),
      250,
      scrollable: scrollable,
    );
    expect(find.text('Showing 11-12 of 12 items'), findsOneWidget);
    expect(find.text('Product 11'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, 1000));
    await tester.pumpAndSettle();
    expect(find.text('Delete selected (10)'), findsOneWidget);
  });
}
