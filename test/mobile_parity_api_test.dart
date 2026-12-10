import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:stockwise_mobile/core/network/api_client.dart';
import 'package:stockwise_mobile/core/network/apis/orders_api.dart';
import 'package:stockwise_mobile/core/network/apis/inventory_api.dart';
import 'package:stockwise_mobile/core/network/apis/reports_api.dart';
import 'package:stockwise_mobile/core/network/apis/settings_api.dart';
import 'package:stockwise_mobile/core/network/session_store.dart';
import 'package:stockwise_mobile/features/auth/auth_service.dart';
import 'package:stockwise_mobile/features/dashboard/dashboard_repository.dart';

void main() {
  test(
    'stock alert snapshots use the organization-scoped Web endpoint',
    () async {
      final mockClient = MockClient((request) async {
        expect(request.method, 'GET');
        expect(request.url.path, '/api/inventory/alerts');
        expect(request.headers['Authorization'], 'Bearer session-token');
        expect(request.headers['X-Organization-ID'], '7');
        return http.Response(
          '[{"product_id":4,"product_name":"Coffee","quantity":20,"status":"Critical"}]',
          200,
        );
      });

      final products = await InventoryApi(ApiClient(client: mockClient))
          .stockAlerts('session-token', 7);
      expect(products.single['product_id'], 4);
      mockClient.close();
    },
  );

  test('dashboard stock flow uses the selected date range', () async {
    final mockClient = MockClient((request) async {
      if (request.url.path == '/api/inventory/') {
        return http.Response(
          jsonEncode([
            {
              'product_id': 1,
              'product_name': 'Coffee',
              'sku': 'COF-1',
              'quantity': 2,
              'reorder_point': 5,
            },
            {
              'product_id': 2,
              'product_name': 'Tea',
              'sku': 'TEA-1',
              'quantity': 20,
              'reorder_point': 5,
            },
            {
              'product_id': 3,
              'product_name': 'Rice',
              'sku': 'RIC-1',
              'quantity': 0,
              'reorder_point': 5,
            },
          ]),
          200,
        );
      }
      if (request.url.path == '/api/orders/') {
        return http.Response('[]', 200);
      }
      expect(request.url.path, '/api/reports/dashboard-stock-flow');
      expect(request.headers['X-Organization-ID'], '7');
      expect(request.url.queryParameters, {'days': '30'});
      return http.Response('{"days":[],"recent_products":[]}', 200);
    });

    final dashboard = await DashboardRepository(ApiClient(client: mockClient))
        .load(token: 'session-token', organizationId: 7, days: 30);
    expect(dashboard.lowStockCount, 1);
    expect(dashboard.criticalCount, 1);
    expect(
      dashboard.stockAlertProducts.map((product) => product['product_id']),
      [1, 3],
    );
    mockClient.close();
  });

  test('manual registration uses the mobile registration endpoint', () async {
    final mockClient = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/auth/register');
      expect(request.headers['X-StockWise-Client'], 'mobile');
      expect(jsonDecode(request.body), {
        'name': 'Taylor Stock',
        'email': 'taylor@example.com',
        'password': 'StrongPassword!123',
      });
      return http.Response(
        '{"message":"Check your Gmail inbox for an 8-digit verification code."}',
        202,
      );
    });

    final auth = AuthService(
      ApiClient(client: mockClient),
      const SessionStore(),
    );
    await auth.register(
      name: 'Taylor Stock',
      email: 'Taylor@Example.com',
      password: 'StrongPassword!123',
    );
    mockClient.close();
  });

  test(
    'password reset submits the token through the mobile auth endpoint',
    () async {
      final resetToken = 't' * 40;
      final mockClient = MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/auth/reset-password');
        expect(request.headers['X-StockWise-Client'], 'mobile');
        expect(jsonDecode(request.body), {
          'token': resetToken,
          'new_password': 'StrongPassword!123',
        });
        return http.Response('', 204);
      });

      final auth = AuthService(
        ApiClient(client: mockClient),
        const SessionStore(),
      );
      await auth.resetPassword(resetToken, 'StrongPassword!123');
      mockClient.close();
    },
  );

  test('open purchase orders can be updated with scoped order data', () async {
    final mockClient = MockClient((request) async {
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/orders/15');
      expect(request.headers['X-Organization-ID'], '7');
      expect(request.headers['Authorization'], 'Bearer session-token');
      expect(jsonDecode(request.body), {
        'notes': 'Updated delivery date',
        'items': [
          {'product_id': 3, 'quantity_ordered': 8, 'unit_price': 2.5},
        ],
      });
      return http.Response('{"order_id":15}', 200);
    });

    await OrdersApi(ApiClient(client: mockClient))
        .updateOrder('session-token', 7, 15, [
          {'product_id': 3, 'quantity_ordered': 8, 'unit_price': 2.5},
        ], 'Updated delivery date');
    mockClient.close();
  });

  test(
    'usage analytics reports and records organization-scoped page views',
    () async {
      var requestNumber = 0;
      final mockClient = MockClient((request) async {
        expect(request.headers['X-Organization-ID'], '7');
        if (requestNumber++ == 0) {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/reports/usage-analytics');
          expect(request.url.queryParameters, {'days': '30'});
          return http.Response(
            '{"days":30,"total_views":2,"by_page":[{"page":"dashboard","views":2}]}',
            200,
          );
        }
        expect(request.method, 'POST');
        expect(request.url.path, '/api/reports/usage-analytics/page-view');
        expect(jsonDecode(request.body), {'page': 'dashboard'});
        return http.Response('', 204);
      });

      final api = ReportsApi(ApiClient(client: mockClient));
      final summary = await api.usageAnalytics('session-token', 7);
      await api.recordPageView('session-token', 7, 'dashboard');

      expect(summary['total_views'], 2);
      expect(requestNumber, 2);
      mockClient.close();
    },
  );

  test('profile image updates use the existing settings endpoint', () async {
    final mockClient = MockClient((request) async {
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/settings/avatar');
      expect(request.headers['Authorization'], 'Bearer session-token');
      expect(jsonDecode(request.body), {
        'avatar_data': 'data:image/png;base64,abc',
      });
      return http.Response('{"avatar_data":"data:image/png;base64,abc"}', 200);
    });

    final response = await SettingsApi(ApiClient(client: mockClient))
        .updateAvatar('session-token', 'data:image/png;base64,abc');

    expect(response['avatar_data'], 'data:image/png;base64,abc');
    mockClient.close();
  });
}
