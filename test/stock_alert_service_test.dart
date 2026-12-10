import 'package:flutter_test/flutter_test.dart';
import 'package:stockwise_mobile/features/notifications/stock_alert_service.dart';

void main() {
  test('stock alert transitions match Web baseline and recovery rules', () {
    final products = [
      {
        'product_id': 1,
        'product_name': 'Coffee',
        'quantity': 40,
        'status': 'Low stock',
      },
      {
        'product_id': 2,
        'product_name': 'Tea',
        'quantity': 40,
        'status': 'Low stock',
      },
      {
        'product_id': 3,
        'product_name': 'Rice',
        'quantity': 0,
        'status': 'Critical',
      },
    ];

    expect(stockAlertTransitions(null, products), isEmpty);

    final transitions = stockAlertTransitions({
      1: 'in-stock',
      2: 'out-of-stock',
    }, products);
    expect(transitions.map((transition) => transition.productId), [1, 3]);
    expect(transitions.last.status, 'out-of-stock');
  });
}
