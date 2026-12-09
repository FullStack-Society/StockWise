import '../api_client.dart';
import '../api_response.dart';

class InventoryApi {
  InventoryApi(this.client);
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
    return rowsFromApi(response);
  }

  Future<List<Map<String, dynamic>>> stockAlerts(
    String token,
    int orgId,
  ) async => rowsFromApi(
    await client.get(
      '/api/inventory/alerts',
      token: token,
      organizationId: orgId,
    ),
  );

  Future<List<Map<String, dynamic>>> categories(
    String token,
    int orgId,
  ) async => rowsFromApi(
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
  ) async => mapFromApi(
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
  ) async => mapFromApi(
    await client.post(
      '/api/inventory/',
      token: token,
      organizationId: orgId,
      body: input,
    ),
  );

  Future<Map<String, dynamic>> updateProduct(
    String token,
    int orgId,
    int productId,
    Map<String, dynamic> input,
  ) async => mapFromApi(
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
  ) async => mapFromApi(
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
  }) async => rowsFromApi(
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
    return mapFromApi(response);
  }
}
