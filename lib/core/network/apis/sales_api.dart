import 'dart:math';

import '../api_client.dart';
import '../api_response.dart';

class SalesApi {
  SalesApi(this.client);
  final ApiClient client;

  Future<Map<String, dynamic>> checkout(
    String token,
    int orgId,
    String payment,
    List<Map<String, int>> items,
  ) async => mapFromApi(
    await client.post(
      '/api/sales/',
      token: token,
      organizationId: orgId,
      body: {'sale_id': _uuid(), 'payment_method': payment, 'items': items},
    ),
  );

  Future<String?> merchantQr(String token, int orgId) async {
    final result = mapFromApi(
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
