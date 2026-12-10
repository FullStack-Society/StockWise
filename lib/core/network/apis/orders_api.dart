import '../api_client.dart';
import '../api_response.dart';

class OrdersApi {
  OrdersApi(this.client);
  final ApiClient client;

  Future<List<Map<String, dynamic>>> orders(String token, int orgId) async =>
      rowsFromApi(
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
  ) async => rowsFromApi(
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
  ) async => mapFromApi(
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

  Future<Map<String, dynamic>> updateOrder(
    String token,
    int orgId,
    int orderId,
    List<Map<String, dynamic>> items,
    String notes,
  ) async => mapFromApi(
    await client.put(
      '/api/orders/$orderId',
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
  ) async => mapFromApi(
    await client.post(
      '/api/orders/$orderId/items/$itemId/receive',
      token: token,
      organizationId: orgId,
      body: {'quantity': quantity},
    ),
  );
}
