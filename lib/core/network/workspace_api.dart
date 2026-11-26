import 'dart:math';

import 'api_client.dart';

class WorkspaceApi {
  WorkspaceApi(this.client);
  final ApiClient client;

  Future<List<Map<String, dynamic>>> inventory(
    String token,
    int orgId, {
    String search = '',
    String? stockStatus,
  }) async {
    final response = await client.get(
      '/api/inventory/',
      token: token,
      organizationId: orgId,
      query: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'stock_status': ?stockStatus,
      },
    );
    return _rows(response);
  }

  Future<Map<String, dynamic>> createProduct(
    String token,
    int orgId,
    Map<String, dynamic> input,
  ) async {
    final response = await client.post(
      '/api/inventory/',
      token: token,
      organizationId: orgId,
      body: input,
    );
    return _map(response);
  }

  Future<Map<String, dynamic>> stocktake(
    String token,
    int orgId,
    int productId,
    int quantity,
  ) async {
    final response = await client.post(
      '/api/inventory/$productId/stocktake',
      token: token,
      organizationId: orgId,
      body: {
        'counted_quantity': quantity,
        'remarks': 'Stock count recorded in StockWise mobile',
      },
    );
    return _map(response);
  }

  Future<List<Map<String, dynamic>>> orders(String token, int orgId) async =>
      _rows(
        await client.get(
          '/api/orders/',
          token: token,
          organizationId: orgId,
          query: {'limit': '200'},
        ),
      );

  Future<Map<String, dynamic>> createOrder(
    String token,
    int orgId,
    int productId,
    int quantity,
    double price,
    String notes,
  ) async => _map(
    await client.post(
      '/api/orders/',
      token: token,
      organizationId: orgId,
      body: {
        'notes': notes.trim().isEmpty ? null : notes.trim(),
        'items': [
          {
            'product_id': productId,
            'quantity_ordered': quantity,
            'unit_price': price,
          },
        ],
      },
    ),
  );

  Future<Map<String, dynamic>> receiveOrderItem(
    String token,
    int orgId,
    int orderId,
    int itemId,
    int quantity,
  ) async => _map(
    await client.post(
      '/api/orders/$orderId/items/$itemId/receive',
      token: token,
      organizationId: orgId,
      body: {'quantity': quantity},
    ),
  );

  Future<Map<String, dynamic>> checkout(
    String token,
    int orgId,
    String payment,
    List<Map<String, int>> items,
  ) async => _map(
    await client.post(
      '/api/sales/',
      token: token,
      organizationId: orgId,
      body: {'sale_id': _uuid(), 'payment_method': payment, 'items': items},
    ),
  );

  Future<Map<String, dynamic>> report(
    String token,
    int orgId,
    int days,
  ) async => _map(
    await client.get(
      '/api/reports/inventory',
      token: token,
      organizationId: orgId,
      query: {'days': '$days'},
    ),
  );

  Future<List<Map<String, dynamic>>> members(
    String token,
    String email,
    int orgId,
  ) async => _rows(
    await client.get(
      '/api/organizations/$orgId/members',
      token: token,
      organizationId: orgId,
      query: {'actor_email': email},
    ),
  );

  Future<void> invite(
    String token,
    String email,
    int orgId,
    String inviteEmail,
    String role,
  ) async {
    await client.post(
      '/api/organizations/$orgId/invitations',
      token: token,
      organizationId: orgId,
      body: {
        'actor_email': email,
        'email': inviteEmail.trim().toLowerCase(),
        'role': role,
      },
    );
  }

  Future<void> removeMember(
    String token,
    String actorEmail,
    int orgId,
    String memberEmail,
  ) async {
    await client.delete(
      '/api/organizations/$orgId/members/${Uri.encodeComponent(memberEmail)}',
      token: token,
      organizationId: orgId,
      query: {'actor_email': actorEmail},
    );
  }

  Future<Map<String, dynamic>> settings(String token) async =>
      _map(await client.get('/api/settings/', token: token));

  Future<Map<String, dynamic>> updateProfile(
    String token,
    String name,
    String timezone,
  ) async => _map(
    await client.put(
      '/api/settings/profile',
      token: token,
      body: {'name': name.trim(), 'timezone': timezone},
    ),
  );

  Future<Map<String, dynamic>> inventoryDefaults(String token) async =>
      _map(await client.get('/api/settings/inventory-defaults', token: token));

  Future<void> updateInventoryDefaults(String token, int reorderPoint) async {
    await client.put(
      '/api/settings/inventory-defaults',
      token: token,
      body: {'default_reorder_point': reorderPoint},
    );
  }

  List<Map<String, dynamic>> _rows(dynamic data) => data is List
      ? data
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
      : data is Map && data['items'] is List
      ? (data['items'] as List)
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
      : const [];

  Map<String, dynamic> _map(dynamic data) =>
      data is Map ? Map<String, dynamic>.from(data) : <String, dynamic>{};

  String _uuid() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes
        .map((value) => value.toRadixString(16).padLeft(2, '0'))
        .join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }
}
