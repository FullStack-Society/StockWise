import '../../core/network/api_client.dart';

class DashboardData {
  const DashboardData({
    required this.totalUnits,
    required this.lowStockCount,
    required this.criticalCount,
    required this.openOrdersCount,
    required this.stockAlertProducts,
    required this.recentProducts,
    required this.flowDays,
  });
  final int totalUnits;
  final int lowStockCount;
  final int criticalCount;
  final int openOrdersCount;
  final List<Map<String, dynamic>> stockAlertProducts;
  final List<Map<String, dynamic>> recentProducts;
  final List<Map<String, dynamic>> flowDays;
}

class DashboardRepository {
  DashboardRepository(this._api);
  final ApiClient _api;

  Future<DashboardData> load({
    required String token,
    required int organizationId,
    int days = 7,
  }) async {
    final responses = await Future.wait([
      _api.get(
        '/api/inventory/',
        token: token,
        organizationId: organizationId,
        query: {'page_size': '100'},
      ),
      _api.get(
        '/api/orders/',
        token: token,
        organizationId: organizationId,
        query: {'limit': '100'},
      ),
      _api.get(
        '/api/reports/dashboard-stock-flow',
        token: token,
        organizationId: organizationId,
        query: {'days': '$days'},
      ),
    ]);
    final products = _rows(responses[0]);
    final orders = _rows(responses[1]);
    final flow = responses[2] is Map
        ? Map<String, dynamic>.from(responses[2] as Map)
        : <String, dynamic>{};
    final totalUnits = products.fold<int>(
      0,
      (total, row) => total + _int(row['quantity']),
    );
    final critical = products.where((row) => _int(row['quantity']) <= 0).length;
    final lowStock = products.where((row) {
      final quantity = _int(row['quantity']);
      final reorderPoint = _int(row['reorder_point']);
      return quantity > 0 && quantity <= reorderPoint;
    }).length;
    final stockAlertProducts = products.where((row) {
      final quantity = _int(row['quantity']);
      final reorderPoint = _int(row['reorder_point']);
      return quantity <= 0 || quantity <= reorderPoint;
    }).toList();
    final openOrders = orders.where((order) {
      final status = (order['status'] ?? order['order_status'] ?? '')
          .toString()
          .toLowerCase();
      return status != 'received' &&
          status != 'complete' &&
          status != 'completed';
    }).length;
    return DashboardData(
      totalUnits: totalUnits,
      lowStockCount: lowStock,
      criticalCount: critical,
      openOrdersCount: openOrders,
      stockAlertProducts: stockAlertProducts,
      recentProducts: _mapRows(flow['recent_products']).take(5).toList(),
      flowDays: _mapRows(flow['days']),
    );
  }

  List<Map<String, dynamic>> _rows(dynamic response) {
    if (response is List) return _mapRows(response);
    if (response is Map && response['items'] is List) {
      return _mapRows(response['items']);
    }
    return const [];
  }

  List<Map<String, dynamic>> _mapRows(dynamic rows) => rows is List
      ? rows
            .whereType<Map>()
            .map((row) => Map<String, dynamic>.from(row))
            .toList()
      : const [];

  int _int(dynamic value, {int fallback = 0}) =>
      int.tryParse(value?.toString() ?? '') ?? fallback;
}
