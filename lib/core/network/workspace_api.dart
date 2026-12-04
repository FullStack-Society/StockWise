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
    int? categoryId,
  }) async {
    final response = await client.get(
      '/api/inventory/',
      token: token,
      organizationId: orgId,
      query: {
        if (search.trim().isNotEmpty) 'search': search.trim(),
        'stock_status': ?stockStatus,
        if (categoryId != null) 'category_id': '$categoryId',
      },
    );
    return _rows(response);
  }

  Future<List<Map<String, dynamic>>> categories(
    String token,
    int orgId,
  ) async => _rows(
    await client.get(
      '/api/inventory/categories/',
      token: token,
      organizationId: orgId,
    ),
  );

  Future<Map<String, dynamic>> createCategory(
    String token,
    int orgId,
    String name,
  ) async => _map(
    await client.post(
      '/api/inventory/categories/',
      token: token,
      organizationId: orgId,
      body: {'category_name': name.trim()},
    ),
  );

  Future<void> deleteCategory(String token, int orgId, int categoryId) async {
    await client.delete(
      '/api/inventory/categories/$categoryId',
      token: token,
      organizationId: orgId,
    );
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

  Future<Map<String, dynamic>> updateProduct(
    String token,
    int orgId,
    int productId,
    Map<String, dynamic> input,
  ) async => _map(
    await client.put(
      '/api/inventory/$productId',
      token: token,
      organizationId: orgId,
      body: input,
    ),
  );

  Future<void> deleteProduct(String token, int orgId, int productId) async {
    await client.delete(
      '/api/inventory/$productId',
      token: token,
      organizationId: orgId,
    );
  }

  Future<Map<String, dynamic>> adjustStock(
    String token,
    int orgId,
    int productId,
    String type,
    int quantity,
    String remarks,
  ) async => _map(
    await client.post(
      '/api/inventory/$productId/movements',
      token: token,
      organizationId: orgId,
      body: {
        'transaction_type': type,
        'quantity': quantity,
        'remarks': remarks,
      },
    ),
  );

  Future<List<Map<String, dynamic>>> inventoryMovements(
    String token,
    int orgId, {
    int? productId,
  }) async => _rows(
    await client.get(
      '/api/inventory/movements',
      token: token,
      organizationId: orgId,
      query: {
        'limit': '200',
        if (productId != null) 'product_id': '$productId',
      },
    ),
  );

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

  Future<List<Map<String, dynamic>>> orderHistory(
    String token,
    int orgId,
  ) async => _rows(
    await client.get(
      '/api/orders/history',
      token: token,
      organizationId: orgId,
      query: {'limit': '500'},
    ),
  );

  Future<void> deleteOrder(String token, int orgId, int orderId) async {
    await client.delete(
      '/api/orders/$orderId',
      token: token,
      organizationId: orgId,
    );
  }

  Future<Map<String, dynamic>> createOrder(
    String token,
    int orgId,
    List<Map<String, dynamic>> items,
    String notes,
  ) async => _map(
    await client.post(
      '/api/orders/',
      token: token,
      organizationId: orgId,
      body: {
        'notes': notes.trim().isEmpty ? null : notes.trim(),
        'items': items,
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

  Future<String?> merchantQr(String token, int orgId) async {
    final result = _map(
      await client.get(
        '/api/sales/merchant-qr',
        token: token,
        organizationId: orgId,
      ),
    );
    return result['image_data']?.toString();
  }

  Future<void> updateMerchantQr(
    String token,
    int orgId,
    String? imageData,
  ) async {
    await client.put(
      '/api/sales/merchant-qr',
      token: token,
      organizationId: orgId,
      body: {'image_data': imageData},
    );
  }

  Future<Map<String, dynamic>> report(
    String token,
    int orgId,
    int days, {
    int offset = 0,
  }) async => _map(
    await client.get(
      '/api/reports/inventory',
      token: token,
      organizationId: orgId,
      query: {'days': '$days', 'offset': '$offset'},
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

  Future<void> changeMemberRole(
    String token,
    String actorEmail,
    int orgId,
    String memberEmail,
    String role,
  ) async {
    await client.put(
      '/api/organizations/$orgId/members/${Uri.encodeComponent(memberEmail)}/role',
      token: token,
      organizationId: orgId,
      body: {'actor_email': actorEmail, 'role': role},
    );
  }

  Future<void> leaveOrganization(String token, int orgId, String email) async {
    await client.post(
      '/api/organizations/$orgId/leave',
      token: token,
      organizationId: orgId,
      query: {'email': email},
    );
  }

  Future<Map<String, dynamic>> updateOrganization(
    String token,
    int orgId,
    String email,
    String name,
  ) async => _map(
    await client.put(
      '/api/organizations/$orgId',
      token: token,
      organizationId: orgId,
      body: {'actor_email': email, 'organization_name': name.trim()},
    ),
  );

  Future<void> transferOwnership(
    String token,
    int orgId,
    String actorEmail,
    String targetEmail,
  ) async {
    await client.post(
      '/api/organizations/$orgId/transfer-ownership',
      token: token,
      organizationId: orgId,
      body: {
        'actor_email': actorEmail,
        'target_email': targetEmail.trim().toLowerCase(),
      },
    );
  }

  Future<void> deleteOrganization(String token, int orgId, String email) async {
    await client.delete(
      '/api/organizations/$orgId',
      token: token,
      organizationId: orgId,
      query: {'actor_email': email},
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

  Future<void> updatePassword(
    String token,
    String currentPassword,
    String newPassword,
  ) async {
    await client.put(
      '/api/settings/password',
      token: token,
      body: {'current_password': currentPassword, 'new_password': newPassword},
    );
  }

  Future<void> updatePreferences(
    String token,
    Map<String, dynamic> input,
  ) async {
    await client.put('/api/settings/preferences', token: token, body: input);
  }

  Future<void> updateSecurityPreferences(
    String token,
    Map<String, dynamic> input,
  ) async {
    await client.put(
      '/api/settings/security-privacy-preferences',
      token: token,
      body: input,
    );
  }

  Future<Map<String, dynamic>> securityPreferences(String token) async => _map(
    await client.get(
      '/api/settings/security-privacy-preferences',
      token: token,
    ),
  );

  Future<bool> usageAnalyticsConsent(String token) async {
    final data = _map(
      await client.get('/api/settings/usage-analytics-consent', token: token),
    );
    return data['enabled'] == true;
  }

  Future<void> updateUsageAnalyticsConsent(String token, bool enabled) async {
    await client.put(
      '/api/settings/usage-analytics-consent',
      token: token,
      body: {'enabled': enabled},
    );
  }

  Future<Map<String, dynamic>> twoFactorStatus(String token) async =>
      _map(await client.get('/api/settings/mfa', token: token));

  Future<Map<String, dynamic>> beginTwoFactor(String token) async =>
      _map(await client.post('/api/settings/mfa/enroll', token: token));

  Future<Map<String, dynamic>> confirmTwoFactor(
    String token,
    String code,
  ) async => _map(
    await client.post(
      '/api/settings/mfa/confirm',
      token: token,
      body: {'code': code.trim()},
    ),
  );

  Future<void> disableTwoFactor(String token, String code) async {
    await client.post(
      '/api/settings/mfa/disable',
      token: token,
      body: {'code': code.trim()},
    );
  }

  Future<void> deleteAccount(String token) async {
    await client.delete('/api/settings/account', token: token);
  }

  Future<List<Map<String, dynamic>>> invitations(
    String token,
    String email,
  ) async => _rows(
    await client.get(
      '/api/organizations/invitations',
      token: token,
      query: {'email': email},
    ),
  );

  Future<Map<String, dynamic>> respondToInvitation(
    String token,
    int invitationId,
    String email,
    bool accept,
  ) async => _map(
    await client.post(
      '/api/organizations/invitations/$invitationId/respond',
      token: token,
      body: {'email': email, 'accept': accept},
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
