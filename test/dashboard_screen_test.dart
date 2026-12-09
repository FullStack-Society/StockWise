import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stockwise_mobile/core/network/api_client.dart';
import 'package:stockwise_mobile/features/dashboard/dashboard_repository.dart';
import 'package:stockwise_mobile/features/dashboard/dashboard_screen.dart';

void main() {
  testWidgets('stock alert opens the affected product and uses singular copy', (
    tester,
  ) async {
    await _setTestViewport(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardScreen(
            token: 'token',
            organizationId: 7,
            organizationName: 'Test',
            onOpenInventory: () {},
            onOpenOrders: () {},
            onUnauthorized: () {},
            repository: _FakeDashboardRepository(
              _dashboardData([
                {
                  'product_id': 1,
                  'product_name': 'Coffee',
                  'sku': 'COF-1',
                  'quantity': 2,
                  'reorder_point': 5,
                },
              ]),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final alert = find.text('1 product is at or below its reorder point.');
    expect(alert, findsOneWidget);
    await tester.tap(alert);
    await tester.pumpAndSettle();

    expect(find.text('Stock alerts (1)'), findsOneWidget);
    expect(find.text('Coffee'), findsOneWidget);
    expect(find.text('COF-1 · 2 in stock · reorder point 5'), findsOneWidget);
  });

  testWidgets('stock alert uses plural copy for multiple products', (
    tester,
  ) async {
    await _setTestViewport(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardScreen(
            token: 'token',
            organizationId: 7,
            organizationName: 'Test',
            onOpenInventory: () {},
            onOpenOrders: () {},
            onUnauthorized: () {},
            repository: _FakeDashboardRepository(
              _dashboardData([
                {'product_id': 1, 'product_name': 'Coffee', 'quantity': 2},
                {'product_id': 2, 'product_name': 'Tea', 'quantity': 0},
              ]),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('2 products are at or below their reorder points.'),
      findsOneWidget,
    );
  });
}

Future<void> _setTestViewport(WidgetTester tester) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

DashboardData _dashboardData(List<Map<String, dynamic>> stockAlerts) =>
    DashboardData(
      totalUnits: 10,
      lowStockCount: stockAlerts
          .where((product) => (product['quantity'] as int) > 0)
          .length,
      criticalCount: stockAlerts
          .where((product) => (product['quantity'] as int) <= 0)
          .length,
      openOrdersCount: 0,
      stockAlertProducts: stockAlerts,
      recentProducts: const [],
      flowDays: const [],
    );

class _FakeDashboardRepository extends DashboardRepository {
  _FakeDashboardRepository(this.data) : super(ApiClient());

  final DashboardData data;

  @override
  Future<DashboardData> load({
    required String token,
    required int organizationId,
    int days = 7,
  }) async => data;
}
